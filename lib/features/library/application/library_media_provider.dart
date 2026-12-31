/// Stream of all library media (manual provider — avoids riverpod_generator + Drift edge case).
library;

import 'dart:async';

import 'package:enjoy_player/core/utils/stream_combine_latest.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/features/library/application/library_search_provider.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Up to 12 most recently updated items for [HomeScreen] (pre-sorted).
///
/// Served from the registry's `LIMIT 12 ORDER BY updated_at DESC` merge
/// (issue #810 D6) — the full library is no longer sorted in Dart on every
/// table write. Applies the same library-wide dedupe as
/// [libraryFilteredListsProvider]: a Drift tick that re-queries without
/// changing the top-12 still produces a brand-new list, which would
/// otherwise rebuild every `ConsumerWidget` watching this provider. Skip the
/// emission when the new top-12 is element-wise equal to the previous one.
final libraryHomeRecentsProvider = StreamProvider<List<Media>>((ref) {
  const recentLimit = 12;
  final registry = ref.watch(mediaRegistryProvider);
  return registry.watchRecentByUpdatedAt(recentLimit);
});

/// Total library row count per kind, for the library tab headers.
///
/// Counted inside the `MediaRegistry` merge seam from the two DAO halves, so
/// `LocalLibraryTabView` reads `List.length` rather than walking the whole
/// merged `List<Media>` on every library table write (issue #818). This is the
/// unfiltered total, so a search query still reports "N of M" against the full
/// library rather than the narrowed list.
///
/// Dedupe repeats the registry's own gate so the provider's contract holds on
/// its own: a Drift tick that re-queries without changing either count must not
/// rebuild the tab bodies.
final libraryKindCountsProvider = StreamProvider<({int audio, int video})>((
  ref,
) {
  return ref
      .watch(mediaRegistryProvider)
      .watchKindCounts()
      .distinctBy((previous, current) => previous == current);
});

final libraryUnfilteredListsProvider =
    StreamProvider<({List<Media> audio, List<Media> video})>((ref) {
      final registry = ref.watch(mediaRegistryProvider);
      return combineLatest2(
        registry.watchByKind(MediaKind.audio),
        registry.watchByKind(MediaKind.video),
        (List<Media> audio, List<Media> video) => (audio: audio, video: video),
      ).distinctBy((prev, next) {
        return listEquals(prev.audio, next.audio) &&
            listEquals(prev.video, next.video);
      });
    });

/// Pre-filtered audio/video lists for [LibraryScreen], newest [Media.updatedAt]
/// first (same ordering as Home recent media).
///
/// Subscribes to [libraryUnfilteredListsProvider] once and filters in Dart when
/// [librarySearchProvider] changes, avoiding SQLite stream teardown/re-query
/// per search keystroke.
final libraryFilteredListsProvider =
    StreamProvider<({List<Media> audio, List<Media> video})>((ref) {
      final controller =
          StreamController<({List<Media> audio, List<Media> video})>();
      ({List<Media> audio, List<Media> video})? latestRaw;
      String latestQuery = ref.read(librarySearchProvider);

      void emitFiltered() {
        final raw = latestRaw;
        if (raw == null || controller.isClosed) return;
        controller.add((
          audio: _filterMediaByQuery(raw.audio, latestQuery),
          video: _filterMediaByQuery(raw.video, latestQuery),
        ));
      }

      ref.listen(libraryUnfilteredListsProvider, (_, next) {
        next.when(
          data: (raw) {
            latestRaw = raw;
            emitFiltered();
          },
          error: (e, st) {
            if (!controller.isClosed) controller.addError(e, st);
          },
          loading: () {},
        );
      }, fireImmediately: true);

      ref.listen(librarySearchProvider, (_, next) {
        latestQuery = next;
        emitFiltered();
      });

      ref.onDispose(controller.close);
      return controller.stream.distinctBy((prev, next) {
        return listEquals(prev.audio, next.audio) &&
            listEquals(prev.video, next.video);
      });
    });

List<Media> _filterMediaByQuery(List<Media> items, String query) {
  if (query.isEmpty) return items;
  final lower = query.toLowerCase();
  return items.where((m) => m.title.toLowerCase().contains(lower)).toList();
}
