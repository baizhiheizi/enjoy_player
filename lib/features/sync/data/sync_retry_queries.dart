/// Drift predicates and [SyncQueueRow] adapters for [SyncRetryPolicy].
library;

import 'dart:math' as math;

import 'package:drift/drift.dart';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/domain/sync_retry_policy.dart';

extension SyncRetryPolicyDriftQueries on SyncRetryPolicy {
  /// SQL form of [SyncRetryPolicy.isPermanentlyFailed] derived from [maxRetries].
  Expression<bool> permanentlyFailed(GeneratedColumn<int> retryCount) =>
      retryCount.isBiggerOrEqualValue(maxRetries);

  /// SQL complement of [permanentlyFailed] for rows still eligible for retry.
  Expression<bool> eligible(GeneratedColumn<int> retryCount) =>
      retryCount.isSmallerThanValue(maxRetries);

  /// Whether [item]'s (optionally jittered) backoff window has elapsed.
  bool backoffElapsed(SyncQueueRow item) => backoffElapsedAt(
    retryCount: item.retryCount,
    lastAttempt: item.lastAttempt,
    seed: item.id,
  );

  /// Full retry decision for a Drift [SyncQueueRow].
  bool shouldRetry(SyncQueueRow item) => shouldRetryAt(
    retryCount: item.retryCount,
    lastAttempt: item.lastAttempt,
    seed: item.id,
  );

  /// Returns the earliest positive remaining backoff across [rows], or `null`.
  Duration? nextBackoffDelay(Iterable<SyncQueueRow> rows) {
    int? minMs;
    for (final row in rows) {
      if (isPermanentlyFailed(row.retryCount)) continue;
      final remaining = remainingBackoffMsAt(
        retryCount: row.retryCount,
        lastAttempt: row.lastAttempt,
        seed: row.id,
      );
      if (remaining > 0) {
        minMs = minMs == null ? remaining : math.min(minMs, remaining);
      }
    }
    return minMs == null ? null : Duration(milliseconds: minMs);
  }
}
