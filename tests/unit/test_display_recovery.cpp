#include "src/streaming/display_recovery.h"
#include "src/display_device/deferred_mode.h"

#include <future>
#include <gtest/gtest.h>
#include <stdexcept>
#include <thread>

TEST(DisplayRecovery, IdleCaptureReleasesBeforeModeChangeAndReopensAfterwards) {
  using namespace std::chrono_literals;
  using capture = streaming::display_mode_gate_t::capture_t;
  streaming::display_mode_gate_t gate;
  auto owner = std::make_shared<std::atomic_bool>(true);
  display_device::deferred_mode_t mode { "client", "vdd", owner };
  auto backend = std::make_shared<capture>(gate);
  auto encoder = backend;
  auto change = std::async(std::launch::async, [&] {
    return mode.apply_when_released(gate, "client", "vdd", true, [&] {
      EXPECT_TRUE(gate.pending());
      EXPECT_FALSE(backend);
      EXPECT_FALSE(encoder);
      return true;
    });
  });
  // Poll exactly as on a static desktop. No producer frame is signalled.
  const auto deadline = std::chrono::steady_clock::now() + 1s;
  while (!gate.pending() && std::chrono::steady_clock::now() < deadline) std::this_thread::yield();
  ASSERT_TRUE(gate.pending());
  backend.reset();
  auto reopen = std::async(std::launch::async, [&] {
    capture next(gate);
    return gate.generation();
  });
  EXPECT_EQ(reopen.wait_for(5ms), std::future_status::timeout);
  EXPECT_EQ(change.wait_for(0ms), std::future_status::timeout);
  encoder.reset();
  EXPECT_EQ(change.get(), display_device::deferred_mode_t::result_e::done);
  EXPECT_EQ(reopen.get(), 1u);
}

TEST(DisplayRecovery, BusyCaptureTimeoutNeverChangesModeOrBlocksFutureOpens) {
  streaming::display_mode_gate_t gate;
  streaming::display_mode_gate_t::capture_t busy(gate);
  EXPECT_FALSE(gate.try_change(std::chrono::milliseconds(1), [] { ADD_FAILURE(); return true; }));
  EXPECT_FALSE(gate.pending());
  streaming::display_mode_gate_t::capture_t another(gate);
  EXPECT_EQ(gate.generation(), 0u);
}

TEST(DisplayRecovery, DisconnectDuringReleaseCancelsModeChange) {
  using namespace std::chrono_literals;
  streaming::display_mode_gate_t gate;
  auto owner = std::make_shared<std::atomic_bool>(true);
  display_device::deferred_mode_t mode { "client", "vdd", owner };
  auto backend = std::make_unique<streaming::display_mode_gate_t::capture_t>(gate);
  auto result = std::async(std::launch::async, [&] {
    return mode.apply_when_released(gate, "client", "vdd", true, [] { ADD_FAILURE(); return true; });
  });
  const auto deadline = std::chrono::steady_clock::now() + 1s;
  while (!gate.pending() && std::chrono::steady_clock::now() < deadline) std::this_thread::yield();
  EXPECT_TRUE(gate.pending());
  owner->store(false);
  backend.reset();
  EXPECT_EQ(result.get(), display_device::deferred_mode_t::result_e::stale);
  EXPECT_FALSE(gate.pending());
  EXPECT_EQ(gate.generation(), 0u);
}

TEST(DisplayRecovery, AnotherStreamCannotInheritPhysicalDisplayRequest) {
  streaming::display_mode_gate_t gate;
  auto owner = std::make_shared<std::atomic_bool>(true);
  display_device::deferred_mode_t mode { "client", "", owner };
  owner.reset();
  owner = std::make_shared<std::atomic_bool>(true);
  EXPECT_EQ(mode.apply_when_released(gate, "", "", true, [] { ADD_FAILURE(); return true; }), display_device::deferred_mode_t::result_e::stale);
  EXPECT_EQ(gate.generation(), 0u);
}

TEST(DisplayRecovery, ModeExceptionReleasesCaptureWithoutAdvancingGeneration) {
  streaming::display_mode_gate_t gate;
  auto fail = []() -> bool { throw std::runtime_error("mode change failed"); };
  EXPECT_THROW(gate.try_change(std::chrono::milliseconds(1), fail), std::runtime_error);
  ASSERT_FALSE(gate.pending());
  EXPECT_EQ(gate.generation(), 0u);
  streaming::display_mode_gate_t::capture_t reopened(gate);
}

TEST(DisplayRecovery, FailedWriteInvalidatesScaleEvenWhenNextReadMatches) {
  streaming::display_mode_gate_t gate;
  auto owner = std::make_shared<std::atomic_bool>(true);
  display_device::deferred_mode_t mode { "client", "vdd", owner };
  using result = display_device::deferred_mode_t::result_e;
  EXPECT_EQ(mode.apply_when_released(gate, "client", "vdd", true, [] { return false; }), result::retry);
  EXPECT_FALSE(gate.pending());
  EXPECT_EQ(gate.generation(), 1u);
  EXPECT_EQ(mode.apply_when_released(gate, "client", "vdd", false, [] { ADD_FAILURE(); return true; }), result::done);
  EXPECT_EQ(gate.generation(), 1u);
}

TEST(DisplayRecovery, UnlockSkipsReplacedClientsDevicesAndUnrequestedModes) {
  streaming::display_mode_gate_t gate;
  auto owner = std::make_shared<std::atomic_bool>(true);
  display_device::deferred_mode_t mode { "client", "vdd", owner };
  using result = display_device::deferred_mode_t::result_e;
  auto apply = []() { ADD_FAILURE(); return false; };
  EXPECT_EQ(mode.apply_when_released(gate, "other", "vdd", true, apply), result::stale);
  EXPECT_EQ(mode.apply_when_released(gate, "client", "replacement", true, apply), result::stale);
  EXPECT_EQ(mode.apply_when_released(gate, "client", "vdd", false, apply), result::done);
  EXPECT_EQ(gate.generation(), 0u);
}

TEST(DisplayRecovery, UnreadableModeRetriesWithoutInterruptingCapture) {
  streaming::display_mode_gate_t gate;
  auto owner = std::make_shared<std::atomic_bool>(true);
  display_device::deferred_mode_t mode { "client", "vdd", owner };
  using result = display_device::deferred_mode_t::result_e;
  auto unexpected = [] { ADD_FAILURE(); return false; };
  EXPECT_EQ(mode.apply_when_released(gate, "client", "vdd", std::nullopt, unexpected), result::retry);
  EXPECT_FALSE(gate.pending());
  EXPECT_EQ(gate.generation(), 0u);
  EXPECT_EQ(mode.attempts_left, 2);
  EXPECT_EQ(mode.apply_when_released(gate, "client", "vdd", true, [] { return std::nullopt; }), result::retry);
  EXPECT_EQ(gate.generation(), 0u);
  EXPECT_EQ(mode.apply_when_released(gate, "client", "vdd", true, [] { return true; }), result::done);
  EXPECT_EQ(gate.generation(), 1u);
}

TEST(DisplayRecovery, UnlockBoundsPhysicalDisplayModeFailures) {
  streaming::display_mode_gate_t gate;
  auto owner = std::make_shared<std::atomic_bool>(true);
  display_device::deferred_mode_t mode { "client", "", owner };
  using result = display_device::deferred_mode_t::result_e;
  auto apply = []() { return false; };
  EXPECT_EQ(mode.apply_when_released(gate, "", "", true, apply), result::retry);
  EXPECT_EQ(mode.apply_when_released(gate, "", "", true, apply), result::retry);
  EXPECT_EQ(mode.apply_when_released(gate, "", "", true, apply), result::failed);
}

TEST(DisplayRecovery, VirtualTargetWaitsUntilItsNewDisplayAppears) {
  const std::vector<std::string> absent { "physical" };
  EXPECT_FALSE(streaming::select_recovery_display(absent, "", "physical", true));
  EXPECT_FALSE(streaming::select_recovery_display(absent, "old-virtual", "physical", true));
  const std::vector<std::string> restored { "physical", "new-virtual" };
  EXPECT_EQ(streaming::select_recovery_display(restored, "new-virtual", "physical", true), "new-virtual");
}

TEST(DisplayRecovery, PhysicalFallbackAndManualSwitchRemainAvailable) {
  const std::vector<std::string> displays { "physical", "other" };
  EXPECT_EQ(streaming::select_recovery_display(displays, "missing", "physical", false), "physical");
  EXPECT_EQ(streaming::select_recovery_display(displays, "other", "physical", false), "other");
}

TEST(DisplayRecovery, FailedOrSkippedConfigurationDoesNotCommit) {
  int width = 100;
  EXPECT_FALSE(streaming::commit_display_resolution(true, false, [&] { width = 200; }));
  EXPECT_FALSE(streaming::commit_display_resolution(false, true, [&] { width = 200; }));
  EXPECT_EQ(width, 100);
  EXPECT_TRUE(streaming::commit_display_resolution(true, true, [&] { width = 200; }));
  EXPECT_EQ(width, 200);
}

TEST(DisplayRecovery, StoppedSessionsAreJoinedWhileActiveSessionsKeepWaiting) {
  struct session_t {
    bool stopped;
    int *joins;
  };
  int joins_a = 0;
  int joins_b = 0;
  std::vector<std::unique_ptr<session_t>> sessions;
  sessions.push_back(std::make_unique<session_t>(true, &joins_a));
  sessions.push_back(std::make_unique<session_t>(false, &joins_b));
  auto prune = [&] {
    return streaming::retain_active_recovery_sessions(sessions, [](const auto &session) { return session.stopped; }, [](auto &session) { ++*session.joins; });
  };
  EXPECT_TRUE(prune());
  ASSERT_EQ(sessions.size(), 1u);
  EXPECT_EQ(joins_a, 1);
  EXPECT_EQ(joins_b, 0);
  sessions.front()->stopped = true;
  EXPECT_FALSE(prune());
  EXPECT_TRUE(sessions.empty());
  EXPECT_EQ(joins_a, 1);
  EXPECT_EQ(joins_b, 1);
}

TEST(DisplayRecovery, NewSessionInheritsOnlyFromActiveSession) {
  struct session_t {
    bool stopped;
    std::string target;
  };
  std::vector<std::unique_ptr<session_t>> sessions;
  sessions.push_back(std::make_unique<session_t>(true, "vdd"));
  auto choose = [&] {
    return streaming::recovery_session_target(sessions, "physical", [](const auto &session) { return session.stopped; }, [](const auto &session) { return session.target; });
  };
  EXPECT_EQ(choose(), "physical");
  sessions.push_back(std::make_unique<session_t>(false, "active"));
  EXPECT_EQ(choose(), "active");
  sessions.clear();
  EXPECT_EQ(choose(), "physical");
}
