/// Error types thrown by [SyncUploadService] when server responses violate
/// upload invariants.
library;

/// Thrown when a server upload response omits the required `updatedAt` field.
///
/// Without `updatedAt` we cannot trust `serverUpdatedAt` — defaulting to
/// `DateTime.now()` would silently make the local row appear newer than the
/// server and trigger spurious re-uploads that could clobber concurrent
/// server-side edits. The row is left untouched and the sync queue will retry.
class SyncMissingUpdatedAtError extends Error {
  SyncMissingUpdatedAtError(this.entity, this.id);

  final String entity;
  final String id;

  @override
  String toString() =>
      'SyncMissingUpdatedAtError($entity $id): server response missing updatedAt';
}

/// Server reported the entity already exists, but GET-by-id returned 404.
///
/// Retries will not recover (create keeps failing as duplicate; fetch keeps
/// 404). The sync engine marks the queue row permanently failed.
class SyncDuplicateMissingError extends Error {
  SyncDuplicateMissingError(this.entity, this.id);

  final String entity;
  final String id;

  @override
  String toString() =>
      'SyncDuplicateMissingError($entity $id): '
      'create said already exists but GET returned 404';
}
