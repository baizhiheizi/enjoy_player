/// Error classification and action-ordering policy for [SyncEngine].
library;

import 'dart:async' show TimeoutException;
import 'dart:io' show SocketException;

import 'package:http/http.dart' as http;

import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/domain/sync_errors.dart';

enum SyncFailureKind {
  /// Offline / transport failure — pause drain without incrementing `retryCount`.
  offline,

  /// Transient server error (408, 429, 5xx) — retry with jittered backoff.
  transient,

  /// Deterministic failure (non-401/408/429 4xx or unrecoverable conflict).
  permanent,
}

/// Classifies an outbound sync error for retry, pause, or permanent-failure policy.
SyncFailureKind classifySyncError(Object error) {
  if (error is SyncDuplicateMissingError) {
    return SyncFailureKind.permanent;
  }
  if (error is SocketException ||
      error is TimeoutException ||
      error is http.ClientException) {
    return SyncFailureKind.offline;
  }
  if (error is ApiException) {
    final status = error.statusCode;
    // Pause on transport-less or auth-expired errors so retry budgets aren't burned.
    if (status == null || status == 401) {
      return SyncFailureKind.offline;
    }
    if (status == 408 || status == 429 || status >= 500) {
      return SyncFailureKind.transient;
    }
    if (status >= 400 && status < 500) {
      return SyncFailureKind.permanent;
    }
  }
  return SyncFailureKind.transient;
}

/// Redacts [http.ClientException] details because they embed the full URI
/// (including signed direct-upload query parameters).
String safeSyncErrorLabel(Object error) =>
    error is http.ClientException ? '${error.runtimeType}' : '$error';

Object? safeSyncErrorObject(Object error) =>
    error is http.ClientException ? null : error;

/// Prefer deletes before creates/updates for the same entity so a
/// delete-then-reimport cannot race cloud DELETE with POST.
int syncActionProcessOrder(String action) => switch (action) {
  'delete' => 0,
  'update' => 1,
  'create' => 2,
  _ => 3,
};

void sortSyncQueueWork(List<SyncQueueRow> work) {
  work.sort((a, b) {
    final typeCmp = a.entityType.compareTo(b.entityType);
    if (typeCmp != 0) return typeCmp;
    final idCmp = a.entityId.compareTo(b.entityId);
    if (idCmp != 0) return idCmp;
    final actionCmp = syncActionProcessOrder(
      a.action,
    ).compareTo(syncActionProcessOrder(b.action));
    if (actionCmp != 0) return actionCmp;
    return a.createdAt.compareTo(b.createdAt);
  });
}
