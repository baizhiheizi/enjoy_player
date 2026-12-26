/// Retry threshold, exponential backoff math, and wall clock for sync jobs.
library;

/// Retry threshold, backoff schedule, and wall clock for sync queue rows.
class SyncRetryPolicy {
  /// [now], [maxRetries], and [baseDelayMs] are injectable so tests can
  /// pin wall time and shrink the budget deterministically instead of
  /// sleeping past real backoff windows (issue #752).
  SyncRetryPolicy({DateTime Function()? now, int? maxRetries, int? baseDelayMs})
    : _now = now ?? DateTime.now,
      maxRetries = maxRetries ?? defaultMaxRetries,
      baseDelayMs = baseDelayMs ?? defaultBaseDelayMs;

  /// Default retry budget before a row is treated as permanently failed.
  static const int defaultMaxRetries = 5;

  /// Default base delay (ms) for exponential backoff: `baseDelayMs × 2^retryCount`.
  static const int defaultBaseDelayMs = 1000;

  final DateTime Function() _now;

  /// Attempts before a row counts as permanently failed (`retryCount >= maxRetries`).
  final int maxRetries;

  /// Base of the exponential backoff, in milliseconds.
  final int baseDelayMs;

  /// Whether [retryCount] has exhausted the retry budget.
  bool isPermanentlyFailed(int retryCount) => retryCount >= maxRetries;

  /// Backoff before the next attempt: `baseDelayMs × 2^retryCount`.
  ///
  /// Throws [RangeError] outside `0..30`, where the shift would overflow.
  int backoffDelayMs(int retryCount) {
    RangeError.checkValueInInterval(retryCount, 0, 30, 'retryCount');
    return baseDelayMs * (1 << retryCount);
  }

  /// Whether the backoff window for [retryCount] and [lastAttempt] has elapsed.
  ///
  /// A `null` [lastAttempt] is immediately due.
  bool backoffElapsedAt({
    required int retryCount,
    required DateTime? lastAttempt,
  }) {
    if (lastAttempt == null) return true;
    final elapsed = _now().difference(lastAttempt).inMilliseconds;
    return elapsed >= backoffDelayMs(retryCount);
  }

  /// Full retry decision: not [isPermanentlyFailed] and [backoffElapsedAt].
  bool shouldRetryAt({
    required int retryCount,
    required DateTime? lastAttempt,
  }) =>
      !isPermanentlyFailed(retryCount) &&
      backoffElapsedAt(retryCount: retryCount, lastAttempt: lastAttempt);
}
