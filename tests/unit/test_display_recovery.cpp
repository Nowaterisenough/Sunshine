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
