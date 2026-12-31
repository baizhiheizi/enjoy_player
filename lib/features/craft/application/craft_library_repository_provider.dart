/// Riverpod access to [CraftLibraryRepository].
library;

import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/craft/data/craft_library_repository.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'craft_library_repository_provider.g.dart';

@Riverpod(keepAlive: true)
CraftLibraryRepository craftLibraryRepository(Ref ref) {
  final db = ref.watch(appDatabaseProvider);
  return CraftLibraryRepository(
    db,
    FileStorage(),
    enqueueSync: ref.read(syncEnqueueProvider),
    decodeTimelineLines: ref
        .read(transcriptRepositoryProvider)
        .linesForRowPreloaded,
  );
}
