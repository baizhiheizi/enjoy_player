/// Domain models for live sync queue status snapshots.
library;

import 'package:enjoy_player/core/utils/list_equality.dart';
import 'package:meta/meta.dart' show immutable;

/// Pure domain projection of a queued sync row for status presentation.
@immutable
final class SyncQueueDetailItem {
  const SyncQueueDetailItem({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.retryCount,
    this.lastAttempt,
    this.error,
    required this.createdAt,
    required this.isPermanentlyFailed,
  });

  final int id;
  final String entityType;
  final String entityId;
  final String action;
  final int retryCount;
  final DateTime? lastAttempt;
  final String? error;
  final DateTime createdAt;
  final bool isPermanentlyFailed;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SyncQueueDetailItem &&
          other.id == id &&
          other.entityType == entityType &&
          other.entityId == entityId &&
          other.action == action &&
          other.retryCount == retryCount &&
          other.lastAttempt == lastAttempt &&
          other.error == error &&
          other.createdAt == createdAt &&
          other.isPermanentlyFailed == isPermanentlyFailed;

  @override
  int get hashCode => Object.hash(
    id,
    entityType,
    entityId,
    action,
    retryCount,
    lastAttempt,
    error,
    createdAt,
    isPermanentlyFailed,
  );
}

/// Live aggregate counts plus capped pure domain queue items.
@immutable
final class SyncQueueSnapshot {
  const SyncQueueSnapshot({
    required this.retryablePending,
    required this.permanentlyFailed,
    required this.detailItems,
  });

  final int retryablePending;
  final int permanentlyFailed;
  final List<SyncQueueDetailItem> detailItems;

  bool get isFullyCaughtUp => retryablePending == 0 && permanentlyFailed == 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SyncQueueSnapshot &&
          other.retryablePending == retryablePending &&
          other.permanentlyFailed == permanentlyFailed &&
          listEquals(other.detailItems, detailItems);

  @override
  int get hashCode => Object.hash(
    retryablePending,
    permanentlyFailed,
    Object.hashAll(detailItems),
  );
}
