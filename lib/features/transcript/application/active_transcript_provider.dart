/// Providers for the currently selected primary and secondary transcript ids.
library;

import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/dexie_target_type_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'active_transcript_provider.g.dart';

@riverpod
Stream<String?> activeTranscriptId(Ref ref, String mediaId) {
  final db = ref.watch(appDatabaseProvider);
  return Stream.fromFuture(
    ref.watch(dexieTargetTypeForMediaProvider(mediaId).future),
  ).asyncExpand((tt) {
    if (tt == null) return Stream<String?>.value(null);
    return db.echoSessionDao
        .watchActiveTranscriptIds(tt, mediaId)
        .map((row) => row?.transcriptId)
        .distinct();
  });
}

@riverpod
Stream<String?> secondaryTranscriptId(Ref ref, String mediaId) {
  final db = ref.watch(appDatabaseProvider);
  return Stream.fromFuture(
    ref.watch(dexieTargetTypeForMediaProvider(mediaId).future),
  ).asyncExpand((tt) {
    if (tt == null) return Stream<String?>.value(null);
    return db.echoSessionDao
        .watchActiveTranscriptIds(tt, mediaId)
        .map((row) => row?.secondaryTranscriptId)
        .distinct();
  });
}
