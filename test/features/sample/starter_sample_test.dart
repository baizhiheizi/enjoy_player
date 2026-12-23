import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/sample/application/starter_sample_launcher.dart';
import 'package:enjoy_player/features/sample/data/starter_sample_loader.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _DiskAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = await File(key).readAsBytes();
    return ByteData.sublistView(bytes);
  }
}

class _FakeFileStorage extends FileStorage {
  _FakeFileStorage(this.dir);

  final Directory dir;
  int importCalls = 0;

  @override
  Future<FileImportResult> importBytes(
    Uint8List bytes, {
    required String extension,
    String title = 'Crafted audio',
  }) async {
    importCalls++;
    final file = File('${dir.path}/starter.$extension');
    await file.writeAsBytes(bytes);
    return FileImportResult(
      localPath: file.path,
      contentHashHex: 'sample-hash',
      fileSize: bytes.length,
      title: title,
      mtimeMs: 1,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled starter sample manifest and MP3 are valid', () async {
    final loader = StarterSampleLoader(bundle: _DiskAssetBundle());
    final manifest = await loader.loadManifest();
    final bytes = await loader.loadAudioBytes(manifest);

    expect(manifest.schemaVersion, 1);
    expect(manifest.id, 'enjoy-starter-polite-requests-v1');
    expect(manifest.placeholderAudio, isTrue);
    expect(manifest.lines, hasLength(3));
    expect(manifest.lines.first.startMs, 0);
    expect(manifest.lines.first.durationMs, greaterThan(0));
    expect(manifest.lines.first.translationForLocale('zh-CN'), isNotEmpty);
    expect(manifest.lines.first.reusableChunk, isNotEmpty);
    expect(manifest.titleForLocale('zh-CN'), isNot(manifest.title));
    expect(bytes.length, greaterThan(1024));
  });

  test(
    'StarterSampleLauncher imports idempotently with bilingual cues',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'enjoy_sample_test_',
      );
      addTearDown(() => tempDir.delete(recursive: true));
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final storage = _FakeFileStorage(tempDir);
      final launcher = StarterSampleLauncher(
        db: db,
        loader: StarterSampleLoader(bundle: _DiskAssetBundle()),
        storage: storage,
      );

      final first = await launcher.ensureImported(
        userId: 'u1',
        localeTag: 'en-US',
      );
      final second = await launcher.ensureImported(
        userId: 'u1',
        localeTag: 'en-US',
      );

      expect(second.mediaId, first.mediaId);
      expect(storage.importCalls, 1);

      final audio = await MediaRegistry(db).getAudioById(first.mediaId);
      expect(audio, isNotNull);
      expect(audio!.provider, 'user');
      expect(audio.source, 'starter-sample');
      expect(audio.syncStatus, 'local');

      final tracks = await db.transcriptDao.listForTarget(
        'Audio',
        first.mediaId,
      );
      expect(tracks, hasLength(2));

      final launch = launcher.firstLineLaunchRequest(
        mediaId: first.mediaId,
        manifest: first.manifest,
      );
      expect(launch.startSec, 0);
      expect(launch.endSec, 4.8);
      expect(launch.autoplay, isTrue);
      expect(launch.activateClipWindow, isTrue);
      expect(launch.restoreSession, isFalse);
    },
  );
}
