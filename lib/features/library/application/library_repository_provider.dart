/// Riverpod access to [MediaLibraryRepository].
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';

part 'library_repository_provider.g.dart';

@Riverpod(keepAlive: true)
MediaLibraryRepository mediaLibraryRepository(Ref ref) {
  final db = ref.watch(appDatabaseProvider);
  return MediaLibraryRepository(
    db,
    FileStorage(),
    enqueueSync: ref.read(syncEnqueueProvider),
    oembedClient: ref.watch(httpClientProvider),
  );
}
