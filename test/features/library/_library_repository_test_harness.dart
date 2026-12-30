import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:http/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../helpers/temp_dir_cleanup.dart';
import '../../support/test_path_provider.dart';

const kLibraryTestUserId = 'test-user';

typedef SyncEnqueueLog = List<(SyncEntityType, String, SyncAction)>;

/// Isolated temp-directory and in-memory Drift environment for
/// [MediaLibraryRepository] tests.
class LibraryTestEnv {
  LibraryTestEnv._({
    required this.originalPlatform,
    required this.root,
    required this.db,
    required this.repo,
  });

  factory LibraryTestEnv.create() {
    final originalPlatform = PathProviderPlatform.instance;
    final root = Directory.systemTemp.createTempSync(
      'enjoy_lib_repo_extra_test',
    );
    PathProviderPlatform.instance = TestPathProvider(root.path);
    final db = AppDatabase(executor: NativeDatabase.memory());
    final repo = MediaLibraryRepository(db, FileStorage());
    return LibraryTestEnv._(
      originalPlatform: originalPlatform,
      root: root,
      db: db,
      repo: repo,
    );
  }

  final PathProviderPlatform originalPlatform;
  final Directory root;
  final AppDatabase db;
  final MediaLibraryRepository repo;

  /// Creates a [MediaLibraryRepository] sharing [db] with optional
  /// [oembedClient] and sync-enqueue recording.
  MediaLibraryRepository buildRepo({
    MockClient? oembedClient,
    SyncEnqueueLog? syncLog,
    Future<void> Function(SyncEntityType, String, SyncAction)? enqueueSync,
  }) => MediaLibraryRepository(
    db,
    FileStorage(),
    oembedClient: oembedClient,
    enqueueSync:
        enqueueSync ??
        (syncLog == null
            ? null
            : (type, id, action) async {
                syncLog.add((type, id, action));
              }),
  );

  /// Restores the platform instance, closes [db], and deletes [root].
  Future<void> dispose() async {
    PathProviderPlatform.instance = originalPlatform;
    await db.close();
    deleteTempDir(root);
  }
}
