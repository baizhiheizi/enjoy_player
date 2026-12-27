import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/data/subtitle/transcript_timeline_codec.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_ffmpeg_runner.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_service.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_rebase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _TestPathProvider extends PathProviderPlatform {
  _TestPathProvider({required this.docsPath, required this.tempPath});

  final String docsPath;
  final String tempPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => docsPath;

  @override
  Future<String?> getTemporaryPath() async => tempPath;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late MediaRegistry registry;
  late Directory docsDir;
  late Directory tempRoot;
  late PathProviderPlatform previousPlatform;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    registry = MediaRegistry(db);
    docsDir = await Directory.systemTemp.createTemp('hl_docs_');
    tempRoot = await Directory.systemTemp.createTemp('hl_temp_');
    previousPlatform = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPathProvider(
      docsPath: docsDir.path,
      tempPath: tempRoot.path,
    );
  });

  tearDown(() async {
    PathProviderPlatform.instance = previousPlatform;
    await db.close();
    if (await docsDir.exists()) await docsDir.delete(recursive: true);
    if (await tempRoot.exists()) await tempRoot.delete(recursive: true);
  });

  Future<void> seedLocalAudio({String id = 'src-1'}) async {
    final now = DateTime.utc(2026, 1, 1);
    await registry.upsertAudio(
      AudioRow(
        id: id,
        aid: 'aid-1',
        provider: 'user',
        title: 'Morning Podcast',
        durationSeconds: 120,
        language: 'en-US',
        localUri: Uri.file(p.join(docsDir.path, 'src.m4a')).toString(),
        syncStatus: 'synced',
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  test(
    'saves rebased bilingual clip, enqueues sync, and cleans temp dir',
    () async {
      await seedLocalAudio();
      final enqueued = <(SyncEntityType, String, SyncAction)>[];
      String? capturedWorkDir;

      final service = HighlightClipService(
        readDb: () => db,
        readRegistry: () => registry,
        fileStorage: FileStorage(),
        enqueueSync: (type, id, action) async =>
            enqueued.add((type, id, action)),
        resolveSourceUri: (_, _) async =>
            Uri.file(p.join(docsDir.path, 'src.m4a')).toString(),
        resolveTempDir: () async => tempRoot,
        runFfmpeg: (request) async {
          capturedWorkDir = request.workDirPath;
          await File(request.outputPath).writeAsBytes([1, 2, 3, 4, 5]);
          return request.outputPath;
        },
      );

      final result = await service.saveClip(
        sourceMediaId: 'src-1',
        signedInUserId: 'user-1',
        language: 'en',
        nativeLanguage: 'zh',
        cues: const [
          HighlightClipSourceCue(
            startMs: 5000,
            endMs: 8000,
            text: 'Sleep on it.',
            translation: '考虑一晚。',
          ),
          HighlightClipSourceCue(
            startMs: 12000,
            endMs: 14000,
            text: 'Sounds fair.',
            translation: '听起来公平。',
          ),
        ],
      );

      final clip = await registry.getAudioById(result.mediaId);
      expect(clip, isNotNull);
      expect(clip!.provider, 'craft');
      expect(clip.source, 'highlight-clip');
      expect(clip.syncStatus, 'pending');
      expect(clip.language, 'en-US');
      expect(clip.translationKey, 'zh');

      final tracks = await db.transcriptDao.listForTarget(
        'Audio',
        result.mediaId,
      );
      expect(tracks, hasLength(2));
      final primary = tracks.firstWhere((t) => t.language == 'en-US');
      final secondary = tracks.firstWhere((t) => t.language == 'zh');
      expect(
        decodeTimelineJson(
          primary.timelineJson,
        ).map((l) => (l.startMs, l.text)),
        [(0, 'Sleep on it.'), (3000, 'Sounds fair.')],
      );
      expect(
        decodeTimelineJson(
          secondary.timelineJson,
        ).map((l) => (l.startMs, l.text)),
        [(0, '考虑一晚。'), (3000, '听起来公平。')],
      );

      expect(enqueued, [
        (SyncEntityType.audio, result.mediaId, SyncAction.create),
      ]);
      expect(capturedWorkDir, isNotNull);
      expect(Directory(capturedWorkDir!).existsSync(), isFalse);
    },
  );

  test('cleans up temp workdir when FFmpeg fails', () async {
    await seedLocalAudio();
    String? capturedWorkDir;

    final service = HighlightClipService(
      readDb: () => db,
      readRegistry: () => registry,
      fileStorage: FileStorage(),
      resolveSourceUri: (_, _) async =>
          Uri.file(p.join(docsDir.path, 'src.m4a')).toString(),
      resolveTempDir: () async => tempRoot,
      runFfmpeg: (request) async {
        capturedWorkDir = request.workDirPath;
        throw const HighlightClipExportException(
          HighlightClipExportFailureReason.ffmpegFailed,
        );
      },
    );

    await expectLater(
      service.saveClip(
        sourceMediaId: 'src-1',
        signedInUserId: 'user-1',
        language: 'en-US',
        cues: const [
          HighlightClipSourceCue(startMs: 0, endMs: 2000, text: 'Hello'),
        ],
      ),
      throwsA(isA<HighlightClipExportException>()),
    );
    expect(capturedWorkDir, isNotNull);
    expect(Directory(capturedWorkDir!).existsSync(), isFalse);
  });

  test('rejects YouTube sources cleanly', () async {
    final now = DateTime.utc(2026, 1, 1);
    await registry.upsertVideo(
      VideoRow(
        id: 'yt-1',
        vid: 'dQw4w9WgXcQ',
        provider: 'youtube',
        title: 'YT',
        durationSeconds: 60,
        language: 'en',
        mediaUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final service = HighlightClipService(
      readDb: () => db,
      readRegistry: () => registry,
      fileStorage: FileStorage(),
      resolveSourceUri: (_, _) async =>
          'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      resolveTempDir: () async => tempRoot,
    );

    expect(
      () => service.saveClip(
        sourceMediaId: 'yt-1',
        signedInUserId: 'user-1',
        language: 'en-US',
        cues: const [
          HighlightClipSourceCue(startMs: 0, endMs: 2000, text: 'Hello'),
        ],
      ),
      throwsA(
        isA<HighlightClipExportException>().having(
          (e) => e.reason,
          'reason',
          HighlightClipExportFailureReason.sourceMissing,
        ),
      ),
    );
  });
}
