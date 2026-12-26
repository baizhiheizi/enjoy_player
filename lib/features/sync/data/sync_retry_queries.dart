/// Drift predicates and [SyncQueueRow] adapters for [SyncRetryPolicy].
library;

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

  /// Whether [item]'s backoff window has elapsed against the policy clock.
  bool backoffElapsed(SyncQueueRow item) => backoffElapsedAt(
    retryCount: item.retryCount,
    lastAttempt: item.lastAttempt,
  );

  /// Full retry decision for a Drift [SyncQueueRow].
  bool shouldRetry(SyncQueueRow item) =>
      shouldRetryAt(retryCount: item.retryCount, lastAttempt: item.lastAttempt);
}
