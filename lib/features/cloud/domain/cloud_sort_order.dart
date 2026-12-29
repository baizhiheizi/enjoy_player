/// Sort options for browsing remote cloud audio and video lists.
library;

import 'package:enjoy_player/features/cloud/domain/remote_library_item.dart';

enum CloudSortOrder {
  newestFirst(sortParam: 'updated_at', directionParam: 'desc'),
  oldestFirst(sortParam: 'updated_at', directionParam: 'asc'),
  titleAsc(sortParam: 'title', directionParam: 'asc'),
  titleDesc(sortParam: 'title', directionParam: 'desc');

  const CloudSortOrder({required this.sortParam, required this.directionParam});

  static const CloudSortOrder defaultOrder = CloudSortOrder.newestFirst;

  final String sortParam;
  final String directionParam;

  /// Compares two remote items matching the backend SQL ordering and tiebreaks.
  int compareItems(RemoteLibraryItem a, RemoteLibraryItem b) {
    return switch (this) {
      CloudSortOrder.newestFirst => _compareByTimestamp(a, b, descending: true),
      CloudSortOrder.oldestFirst => _compareByTimestamp(
        a,
        b,
        descending: false,
      ),
      CloudSortOrder.titleAsc => _compareByTitle(a, b, descending: false),
      CloudSortOrder.titleDesc => _compareByTitle(a, b, descending: true),
    };
  }
}

int _compareByTimestamp(
  RemoteLibraryItem a,
  RemoteLibraryItem b, {
  required bool descending,
}) {
  final updated = _compareNullableDate(
    a.effectiveUpdatedAt,
    b.effectiveUpdatedAt,
    descending: descending,
  );
  if (updated != 0) return updated;
  final created = _compareNullableDate(
    a.effectiveCreatedAt,
    b.effectiveCreatedAt,
    descending: descending,
  );
  if (created != 0) return created;
  return descending ? b.id.compareTo(a.id) : a.id.compareTo(b.id);
}

int _compareNullableDate(DateTime? a, DateTime? b, {required bool descending}) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return descending ? b.compareTo(a) : a.compareTo(b);
}

int _compareByTitle(
  RemoteLibraryItem a,
  RemoteLibraryItem b, {
  required bool descending,
}) {
  final lower = a.title.toLowerCase().compareTo(b.title.toLowerCase());
  if (lower != 0) return descending ? -lower : lower;
  final exact = a.title.compareTo(b.title);
  if (exact != 0) return descending ? -exact : exact;
  return descending ? b.id.compareTo(a.id) : a.id.compareTo(b.id);
}
