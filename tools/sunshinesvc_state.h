/**
 * @file tools/sunshinesvc_state.h
 * @brief Platform-independent lifecycle policy for the Windows GUI agent supervisor.
 */
#pragma once

#include <algorithm>
#include <cstdint>

namespace sunshinesvc {

  constexpr std::uint32_t GUI_RESTART_INITIAL_DELAY_MS = 1000;
  constexpr std::uint32_t GUI_RESTART_MAX_DELAY_MS = 30000;
  constexpr std::uint64_t GUI_RESTART_STABLE_RUNTIME_MS = 60000;
  constexpr std::uint32_t GUI_REATTACH_POLL_MS = 3000;
  constexpr std::uint64_t GUI_CRASH_LOG_REMINDER_MS = 300000;

  class GuiRestartBackoff {
  public:
    std::uint32_t
    next_delay(std::uint64_t previous_runtime_ms = 0) {
      if (previous_runtime_ms >= GUI_RESTART_STABLE_RUNTIME_MS) {
        failures_ = 0;
      }

      const auto shift = std::min(failures_, 5U);
      const auto delay = std::min(
        GUI_RESTART_INITIAL_DELAY_MS << shift,
        GUI_RESTART_MAX_DELAY_MS);
      ++failures_;
      return delay;
    }

    void
    reset() {
      failures_ = 0;
    }

  private:
    std::uint32_t failures_ = 0;
  };

  /// A core that ended without being asked, and sooner than this after it started, counts as a failure of the start (not of a stream).
  constexpr std::uint64_t CORE_STABLE_RUNTIME_MS = 60000;
  constexpr std::uint32_t CORE_RESTART_FIRST_DELAY_MS = 5000;
  constexpr std::uint32_t CORE_RESTART_MAX_DELAY_MS = 60000;
  constexpr std::uint32_t CORE_RESTART_FREE_FAILURES = 2;

  /**
   * @brief How long the service waits before it starts the core again after a core that failed at its start.
   *
   * One install ran 29 cores in a row, each ended by an access violation about 1.3 s after it started (a crash inside the graphics driver at start-up, the
   * crashed thread was the driver's own), a launch every 3 s with a crash report each. The first failures are retried at once as before (a single
   * failure is often a driver that was not ready); from the third quick failure on the wait grows 5, 10, 20, 40 and 60 s, and a core that runs for a minute,
   * or one that ended because it was asked to (a restart, a stop, a change of session), starts the count again.
   */
  class CoreRestartBackoff {
  public:
    /** @return the wait in ms before the next start, on top of the service's own pass interval; 0 when the core is to be started as usual. */
    std::uint32_t
    next_delay(std::uint64_t runtime_ms, bool asked_for) {
      if (asked_for || runtime_ms >= CORE_STABLE_RUNTIME_MS) {
        failures_ = 0;
        return 0;
      }
      ++failures_;
      if (failures_ <= CORE_RESTART_FREE_FAILURES) {
        return 0;
      }
      const auto shift = std::min(failures_ - CORE_RESTART_FREE_FAILURES - 1, 4U);
      return std::min(CORE_RESTART_FIRST_DELAY_MS << shift, CORE_RESTART_MAX_DELAY_MS);
    }

    void
    reset() {
      failures_ = 0;
    }

  private:
    std::uint32_t failures_ = 0;
  };

  /** What the service waits before it starts the core again. */
  struct CoreRestartWait {
    std::uint32_t delay_ms = 0;  ///< the wait before the next start; 0: the core is started as usual in the next pass, and no log line is written
    std::uint64_t not_before_tick = 0;  ///< the tick the next start waits for, written for every end of a core (a zero wait included)
  };

  /**
   * @brief The wait after one end of a core, and the tick the next start is allowed from.
   *
   * The deadline is written for every end, also when the wait is zero: a core that ran for a minute, or one that ended because it was asked to, resets the count,
   * and the deadline of the failures before it must not hold back the start that follows (after the service adopts an external core, an active restart was kept
   * waiting by the old deadline for up to CORE_RESTART_MAX_DELAY_MS). The log line is written for a positive wait only.
   */
  inline CoreRestartWait
  core_restart_wait(CoreRestartBackoff &backoff, std::uint64_t runtime_ms, bool asked_for, std::uint64_t now_tick) {
    const auto delay_ms = backoff.next_delay(runtime_ms, asked_for);
    return { delay_ms, now_tick + delay_ms };
  }

  class GuiAgentRestartPolicy {
  public:
    void
    suppress_launch() {
      launch_suppressed_ = true;
    }

    void
    resume_supervision() {
      launch_suppressed_ = false;
    }

    bool
    launch_allowed() const {
      return !launch_suppressed_;
    }

  private:
    bool launch_suppressed_ = false;
  };

  class GuiAgentCrashLogLimiter {
  public:
    bool
    should_log_exit(std::uint32_t exit_code, std::uint32_t retry_delay_ms, std::uint64_t now_ms) {
      const bool changed = !has_last_exit_ ||
                           exit_code != last_exit_code_ ||
                           retry_delay_ms != last_retry_delay_ms_;
      const bool reminder_due = has_last_exit_ &&
                                now_ms - last_exit_log_at_ms_ >= GUI_CRASH_LOG_REMINDER_MS;
      const bool should_log = changed || reminder_due;
      has_last_exit_ = true;
      last_exit_code_ = exit_code;
      last_retry_delay_ms_ = retry_delay_ms;
      if (should_log) {
        last_exit_log_at_ms_ = now_ms;
      }
      acquisition_log_pending_ = should_log;
      return should_log;
    }

    bool
    should_log_acquisition(bool recovered_from_error) {
      const bool should_log = acquisition_log_pending_ || recovered_from_error;
      acquisition_log_pending_ = false;
      return should_log;
    }

    void
    reset() {
      has_last_exit_ = false;
      last_exit_code_ = 0;
      last_retry_delay_ms_ = 0;
      last_exit_log_at_ms_ = 0;
      acquisition_log_pending_ = true;
    }

  private:
    bool has_last_exit_ = false;
    bool acquisition_log_pending_ = true;
    std::uint32_t last_exit_code_ = 0;
    std::uint32_t last_retry_delay_ms_ = 0;
    std::uint64_t last_exit_log_at_ms_ = 0;
  };

}  // namespace sunshinesvc
