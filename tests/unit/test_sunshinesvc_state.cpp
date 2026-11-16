/**
 * @file tests/unit/test_sunshinesvc_state.cpp
 * @brief Tests for the GUI agent lifecycle policy used by sunshinesvc.
 */
#include <tools/sunshinesvc_state.h>

#include <array>
#include <gtest/gtest.h>

TEST(GuiRestartBackoff, BacksOffRepeatedFailures) {
  sunshinesvc::GuiRestartBackoff backoff;
  constexpr std::array expected { 1000U, 2000U, 4000U, 8000U, 16000U, 30000U, 30000U };

  for (std::size_t index = 0; index < expected.size(); ++index) {
    SCOPED_TRACE(index);
    EXPECT_EQ(backoff.next_delay(), expected[index]);
  }
}

TEST(GuiRestartBackoff, ResetsOnlyAfterStableRuntime) {
  sunshinesvc::GuiRestartBackoff backoff;

  EXPECT_EQ(backoff.next_delay(), 1000U);
  EXPECT_EQ(backoff.next_delay(), 2000U);
  EXPECT_EQ(backoff.next_delay(sunshinesvc::GUI_RESTART_STABLE_RUNTIME_MS - 1), 4000U);
  EXPECT_EQ(backoff.next_delay(sunshinesvc::GUI_RESTART_STABLE_RUNTIME_MS), 1000U);
  EXPECT_EQ(backoff.next_delay(), 2000U);
}

TEST(GuiRestartBackoff, ExplicitResetStartsAtInitialDelay) {
  sunshinesvc::GuiRestartBackoff backoff;

  EXPECT_EQ(backoff.next_delay(), 1000U);
  EXPECT_EQ(backoff.next_delay(), 2000U);
  backoff.reset();
  EXPECT_EQ(backoff.next_delay(), 1000U);
}

TEST(GuiAgentRestartPolicy, CleanExitSuppressesLaunchUntilSupervisionResumes) {
  sunshinesvc::GuiAgentRestartPolicy policy;

  EXPECT_TRUE(policy.launch_allowed());
  policy.suppress_launch();
  EXPECT_FALSE(policy.launch_allowed());
  policy.resume_supervision();
  EXPECT_TRUE(policy.launch_allowed());
}

TEST(GuiAgentCrashLogLimiter, LogsStateChangesAndPeriodicReminders) {
  sunshinesvc::GuiAgentCrashLogLimiter limiter;

  EXPECT_TRUE(limiter.should_log_acquisition(false));
  EXPECT_FALSE(limiter.should_log_acquisition(false));

  EXPECT_TRUE(limiter.should_log_exit(1, 1000, 0));
  EXPECT_TRUE(limiter.should_log_acquisition(false));
  EXPECT_FALSE(limiter.should_log_exit(1, 1000, sunshinesvc::GUI_CRASH_LOG_REMINDER_MS - 1));
  EXPECT_FALSE(limiter.should_log_acquisition(false));
  EXPECT_TRUE(limiter.should_log_exit(1, 1000, sunshinesvc::GUI_CRASH_LOG_REMINDER_MS));
  EXPECT_TRUE(limiter.should_log_acquisition(false));

  EXPECT_TRUE(limiter.should_log_exit(1, 2000, sunshinesvc::GUI_CRASH_LOG_REMINDER_MS + 1));
  EXPECT_TRUE(limiter.should_log_exit(2, 2000, sunshinesvc::GUI_CRASH_LOG_REMINDER_MS + 2));
  EXPECT_TRUE(limiter.should_log_acquisition(false));
  EXPECT_TRUE(limiter.should_log_acquisition(true));

  limiter.reset();
  EXPECT_TRUE(limiter.should_log_acquisition(false));
}

TEST(CoreRestartBackoff, FirstTwoQuickFailuresAreRetriedAtOnce) {
  sunshinesvc::CoreRestartBackoff backoff;

  EXPECT_EQ(backoff.next_delay(1300, false), 0U);
  EXPECT_EQ(backoff.next_delay(1300, false), 0U);
}

TEST(CoreRestartBackoff, FurtherQuickFailuresWaitLongerUpToTheLimit) {
  sunshinesvc::CoreRestartBackoff backoff;
  constexpr std::array expected { 0U, 0U, 5000U, 10000U, 20000U, 40000U, 60000U, 60000U };

  for (std::size_t index = 0; index < expected.size(); ++index) {
    SCOPED_TRACE(index);
    EXPECT_EQ(backoff.next_delay(1300, false), expected[index]);
  }
}

TEST(CoreRestartBackoff, ARunOfAMinuteOrAnAskedForExitStartsTheCountAgain) {
  sunshinesvc::CoreRestartBackoff backoff;

  for (int i = 0; i < 4; ++i) backoff.next_delay(1300, false);
  EXPECT_EQ(backoff.next_delay(sunshinesvc::CORE_STABLE_RUNTIME_MS, false), 0U);
  EXPECT_EQ(backoff.next_delay(1300, false), 0U);
  EXPECT_EQ(backoff.next_delay(1300, false), 0U);
  EXPECT_EQ(backoff.next_delay(1300, false), 5000U);

  EXPECT_EQ(backoff.next_delay(500, true), 0U);
  EXPECT_EQ(backoff.next_delay(1300, false), 0U);
}

TEST(CoreRestartBackoff, AZeroWaitReplacesTheDeadlineOfEarlierFailures) {
  sunshinesvc::CoreRestartBackoff backoff;
  constexpr std::uint64_t now_tick = 100'000;

  // three quick failures put the count past its free retries; a fourth one is told to wait
  for (int i = 0; i < 3; ++i) sunshinesvc::core_restart_wait(backoff, 1300, false, now_tick);
  const auto blocked = sunshinesvc::core_restart_wait(backoff, 1300, false, now_tick);
  EXPECT_GT(blocked.delay_ms, 0U);
  EXPECT_EQ(blocked.not_before_tick, now_tick + blocked.delay_ms);

  // a core that ran a minute resets the count: its end clears the deadline, and the next pass may start the core at once
  const auto adopted = sunshinesvc::core_restart_wait(backoff, sunshinesvc::CORE_STABLE_RUNTIME_MS, false, 200'000);
  EXPECT_EQ(adopted.delay_ms, 0U);
  EXPECT_EQ(adopted.not_before_tick, 200'000U);

  // an end the service asked for does the same
  const auto asked_for = sunshinesvc::core_restart_wait(backoff, 500, true, 300'000);
  EXPECT_EQ(asked_for.delay_ms, 0U);
  EXPECT_EQ(asked_for.not_before_tick, 300'000U);
}
