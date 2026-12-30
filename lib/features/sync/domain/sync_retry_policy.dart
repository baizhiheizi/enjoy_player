/// Retry threshold, exponential backoff math, and wall clock for sync jobs.
library;

import 'dart:math' as math;

/// Retry threshold, backoff schedule, and wall clock for sync queue rows.
class SyncRetryPolicy {
  /// [now], [maxRetries], [baseDelayMs], [jitterRatio], and [maxBackoffMs] are
  /// injectable so tests can pin wall time and shrink the budget
  /// deterministically (issue #752).
  SyncRetryPolicy({
    DateTime Function()? now,
    int? maxRetries,
    int? baseDelayMs,
    double? jitterRatio,
    int? maxBackoffMs,
  }) : _now = now ?? DateTime.now,
       maxRetries = maxRetries ?? defaultMaxRetries,
       baseDelayMs = baseDelayMs ?? defaultBaseDelayMs,
       jitterRatio = jitterRatio ?? 0.0,
       maxBackoffMs = maxBackoffMs ?? defaultMaxBackoffMs;

  /// Default retry budget before a row is treated as permanently failed.
  static const int defaultMaxRetries = 5;

  /// Default base delay (ms) for exponential backoff: `baseDelayMs × 2^retryCount`.
  static const int defaultBaseDelayMs = 1000;

  /// Default positive jitter fraction applied by [SyncEngine] to spread retries.
  static const double defaultJitterRatio = 0.25;

  /// Upper bound on backoff delay (5 minutes).
  static const int defaultMaxBackoffMs = 5 * 60 * 1000;

  final DateTime Function() _now;

  /// Attempts before a row counts as permanently failed (`retryCount >= maxRetries`).
  final int maxRetries;

  /// Base of the exponential backoff, in milliseconds.
  final int baseDelayMs;

  /// Non-negative positive jitter ratio (`0.0` disables jitter).
  final double jitterRatio;

  /// Maximum backoff delay in milliseconds.
  final int maxBackoffMs;

  /// Current wall time from the injected clock.
  DateTime now() => _now();

  /// Whether [retryCount] has exhausted the retry budget.
  bool isPermanentlyFailed(int retryCount) => retryCount >= maxRetries;

  /// Unjittered backoff before the next attempt: `baseDelayMs × 2^retryCount`.
  ///
  /// Throws [RangeError] outside `0..30`, where the shift would overflow.
  int backoffDelayMs(int retryCount) {
    RangeError.checkValueInInterval(retryCount, 0, 30, 'retryCount');
    return baseDelayMs * (1 << retryCount);
  }

  /// Deterministic per-`(seed, retryCount)` positive jittered backoff delay,
  /// capped at [maxBackoffMs].
  ///
  /// Positive jitter keeps the delay `>= min(maxBackoffMs, backoffDelayMs)` so
  /// SQL lower-bound eligibility filters never exclude a row prematurely.
  int jitteredBackoffDelayMs({required int retryCount, required int seed}) {
    final base = math.min(maxBackoffMs, backoffDelayMs(retryCount));
    if (jitterRatio <= 0) return base;
    // Knuth multiplicative hash yields a stable pseudo-random value in [0, 1).
    final mixed =
        ((seed ^ (retryCount * 0x9E3779B1)) * 0x85EBCA6B) & 0x7FFFFFFF;
    final factor = mixed / 0x80000000;
    return math.min(
      maxBackoffMs,
      (base * (1.0 + jitterRatio * factor)).round(),
    );
  }

  /// Remaining backoff milliseconds for [retryCount]/[lastAttempt], or `0` when due.
  int remainingBackoffMsAt({
    required int retryCount,
    required DateTime? lastAttempt,
    int? seed,
  }) {
    if (lastAttempt == null) return 0;
    final delay = seed == null
        ? backoffDelayMs(retryCount)
        : jitteredBackoffDelayMs(retryCount: retryCount, seed: seed);
    final elapsed = _now().difference(lastAttempt).inMilliseconds;
    final remaining = delay - elapsed;
    return remaining > 0 ? remaining : 0;
  }

  /// Whether the backoff window for [retryCount] and [lastAttempt] has elapsed.
  ///
  /// A `null` [lastAttempt] is immediately due.
  bool backoffElapsedAt({
    required int retryCount,
    required DateTime? lastAttempt,
    int? seed,
  }) =>
      remainingBackoffMsAt(
        retryCount: retryCount,
        lastAttempt: lastAttempt,
        seed: seed,
      ) ==
      0;

  /// Full retry decision: not [isPermanentlyFailed] and [backoffElapsedAt].
  bool shouldRetryAt({
    required int retryCount,
    required DateTime? lastAttempt,
    int? seed,
  }) =>
      !isPermanentlyFailed(retryCount) &&
      backoffElapsedAt(
        retryCount: retryCount,
        lastAttempt: lastAttempt,
        seed: seed,
      );
}
