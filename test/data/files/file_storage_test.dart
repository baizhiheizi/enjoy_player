import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cross_file/cross_file.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/files/chunked_file_hash.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../support/test_path_provider.dart';
import '../../helpers/temp_dir_cleanup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'importOrLinkPickedFile links durable path without copying into media/',
    () async {
      final original = PathProviderPlatform.instance;
      final root = Directory.systemTemp.createTempSync(
        'enjoy_file_storage_test',
      );
      PathProviderPlatform.instance = TestPathProvider(root.path);

      addTearDown(() {
        PathProviderPlatform.instance = original;
        deleteTempDir(root);
      });

      const size = 4 * 1024 * 1024;
      final data = Uint8List(size);
      for (var i = 0; i < size; i++) {
        data[i] = (i * 17 + 3) & 0xff;
      }
      final srcPath = p.join(root.path, 'big.bin');
      await File(srcPath).writeAsBytes(data, flush: true);
      final expectedHash = chunkedContentSha256HexFromFileSync(srcPath);

      final storage = FileStorage();
      final result = await storage.importOrLinkPickedFile(
        XFile(srcPath, name: 'big.bin'),
      );

      expect(result.contentHashHex, expectedHash);
      expect(result.fileSize, size);
      expect(result.localPath, srcPath);
      expect(result.mtimeMs, isNotNull);
      expect(File(result.localPath).existsSync(), isTrue);
      expect(await File(result.localPath).readAsBytes(), data);

      final mediaDir = Directory(p.join(root.path, 'media'));
      if (mediaDir.existsSync()) {
        final copies = mediaDir.listSync().whereType<File>().where(
          (f) => !p.basename(f.path).startsWith('.tmp_'),
        );
        expect(copies, isEmpty);
      }
    },
  );

  test(
    'importOrLinkPickedFile copies ephemeral temp path into media/',
    () async {
      final original = PathProviderPlatform.instance;
      final root = Directory.systemTemp.createTempSync(
        'enjoy_file_storage_test',
      );
      PathProviderPlatform.instance = TestPathProvider(root.path);

      addTearDown(() {
        PathProviderPlatform.instance = original;
        deleteTempDir(root);
      });

      final tmpDir = Directory(p.join(root.path, '.os_tmp'))
        ..createSync(recursive: true);
      final data = Uint8List.fromList([7, 7, 7, 7]);
      final srcPath = p.join(tmpDir.path, 'ephemeral.bin');
      await File(srcPath).writeAsBytes(data, flush: true);
      final expectedHash = chunkedContentSha256HexFromFileSync(srcPath);

      final storage = FileStorage();
      final result = await storage.importOrLinkPickedFile(
        XFile(srcPath, name: 'ephemeral.bin'),
      );

      expect(result.contentHashHex, expectedHash);
      expect(result.localPath, isNot(srcPath));
      expect(result.localPath, contains(p.join('media', expectedHash)));
      expect(File(result.localPath).existsSync(), isTrue);
    },
  );

  test('importOrLinkPickedFile succeeds when hash matches', () async {
    final original = PathProviderPlatform.instance;
    final root = Directory.systemTemp.createTempSync('enjoy_file_storage_test');
    PathProviderPlatform.instance = TestPathProvider(root.path);

    addTearDown(() {
      PathProviderPlatform.instance = original;
      deleteTempDir(root);
    });

    final data = Uint8List.fromList([1, 2, 3, 4, 5]);
    final expectedHash = sha256.convert(data).toString();
    final srcPath = p.join(root.path, 'match.bin');
    await File(srcPath).writeAsBytes(data, flush: true);

    final storage = FileStorage();
    final result = await storage.importOrLinkPickedFile(
      XFile(srcPath, name: 'match.bin'),
      expectedHashHex: expectedHash,
    );

    expect(result.contentHashHex, expectedHash);
    expect(File(result.localPath).existsSync(), isTrue);
    expect(result.localPath, srcPath);
  });

  test(
    'importOrLinkPickedFile throws FileFailure when hash mismatches',
    () async {
      final original = PathProviderPlatform.instance;
      final root = Directory.systemTemp.createTempSync(
        'enjoy_file_storage_test',
      );
      PathProviderPlatform.instance = TestPathProvider(root.path);

      addTearDown(() {
        PathProviderPlatform.instance = original;
        deleteTempDir(root);
      });

      final data = Uint8List.fromList([9, 9, 9]);
      final wrongExpected = sha256.convert(Uint8List.fromList([0])).toString();
      final srcPath = p.join(root.path, 'bad.bin');
      await File(srcPath).writeAsBytes(data, flush: true);

      final storage = FileStorage();
      expect(
        () => storage.importOrLinkPickedFile(
          XFile(srcPath, name: 'bad.bin'),
          expectedHashHex: wrongExpected,
        ),
        throwsA(isA<FileFailure>()),
      );

      final mediaDir = Directory(p.join(root.path, 'media'));
      if (mediaDir.existsSync()) {
        final temps = mediaDir.listSync().where(
          (e) => p.basename(e.path).startsWith('.tmp_'),
        );
        expect(temps, isEmpty);
      }
    },
  );

  test(
    'importBytes writes atomically under media/ without leaving temps',
    () async {
      final original = PathProviderPlatform.instance;
      final root = Directory.systemTemp.createTempSync(
        'enjoy_file_storage_test',
      );
      PathProviderPlatform.instance = TestPathProvider(root.path);

      addTearDown(() {
        PathProviderPlatform.instance = original;
        deleteTempDir(root);
      });

      final bytes = Uint8List.fromList([1, 2, 3, 4]);
      final storage = FileStorage();
      final result = await storage.importBytes(bytes, extension: 'mp3');
      expect(result.localPath, contains('${p.separator}media${p.separator}'));
      expect(result.contentHashHex, sha256.convert(bytes).toString());
      expect(await File(result.localPath).readAsBytes(), bytes);

      final temps = Directory(
        p.join(root.path, 'media'),
      ).listSync().where((e) => p.basename(e.path).startsWith('.tmp_'));
      expect(temps, isEmpty);
    },
  );

  test('deleteAppManagedMedia removes only media/ files', () async {
    final original = PathProviderPlatform.instance;
    final root = Directory.systemTemp.createTempSync('enjoy_file_storage_test');
    PathProviderPlatform.instance = TestPathProvider(root.path);

    addTearDown(() {
      PathProviderPlatform.instance = original;
      deleteTempDir(root);
    });

    final media = Directory(p.join(root.path, 'media'))
      ..createSync(recursive: true);
    final managed = File(p.join(media.path, 'x.bin'));
    await managed.writeAsBytes([1]);
    final external = File(p.join(root.path, 'out.bin'));
    await external.writeAsBytes([2]);

    final storage = FileStorage();
    await storage.deleteAppManagedMedia(Uri.file(managed.path).toString());
    await storage.deleteAppManagedMedia(Uri.file(external.path).toString());

    expect(managed.existsSync(), isFalse);
    expect(external.existsSync(), isTrue);
  });

  test(
    'importOrLinkPickedFile skips copy when duplicate ephemeral file already exists',
    () async {
      final original = PathProviderPlatform.instance;
      final root = Directory.systemTemp.createTempSync(
        'enjoy_file_storage_dedupe',
      );
      PathProviderPlatform.instance = TestPathProvider(root.path);

      addTearDown(() {
        PathProviderPlatform.instance = original;
        deleteTempDir(root);
      });

      final tmpDir = Directory(p.join(root.path, '.os_tmp'))
        ..createSync(recursive: true);
      final data = Uint8List.fromList(List.generate(4096, (i) => i & 0xff));
      final srcPath = p.join(tmpDir.path, 'dup.bin');
      await File(srcPath).writeAsBytes(data, flush: true);

      final storage = FileStorage();
      final first = await storage.importOrLinkPickedFile(
        XFile(srcPath, name: 'dup.bin'),
      );
      final destFile = File(first.localPath);
      final sentinelTime = DateTime.utc(2020, 1, 1);
      await destFile.setLastModified(sentinelTime);

      final second = await storage.importOrLinkPickedFile(
        XFile(srcPath, name: 'dup.bin'),
      );
      expect(second.localPath, first.localPath);
      expect(second.contentHashHex, first.contentHashHex);
      expect((await destFile.lastModified()).toUtc(), sentinelTime);
    },
  );

  group('rethrowImportCleanupFailureForTest', () {
    test(
      'preserves original FileFailure, HASH_MISMATCH, and logs cleanup error',
      () {
        final previousLevel = Logger.root.level;
        Logger.root.level = Level.FINE;
        final logged = <LogRecord>[];
        final sub = Logger.root.onRecord.listen((record) {
          if (record.loggerName == 'data.file_storage') {
            logged.add(record);
          }
        });
        addTearDown(() async {
          await sub.cancel();
          Logger.root.level = previousLevel;
        });

        const originalFailure = FileFailure('disk quota exceeded');
        expect(
          () => FileStorage.rethrowImportCleanupFailureForTest(
            originalFailure,
            'delete failed',
            StackTrace.current,
          ),
          throwsA(same(originalFailure)),
        );

        expect(
          () => FileStorage.rethrowImportCleanupFailureForTest(
            'HASH_MISMATCH',
            'unlink denied',
            StackTrace.current,
          ),
          throwsA(
            isA<FileFailure>().having(
              (f) => f.message,
              'message',
              'Hash mismatch: file does not match synced media.',
            ),
          ),
        );

        expect(
          () => FileStorage.rethrowImportCleanupFailureForTest(
            StateError('copy failed'),
            'temp locked',
            StackTrace.current,
          ),
          throwsA(
            isA<FileFailure>().having(
              (f) => f.message,
              'message',
              'Import failed: Bad state: copy failed',
            ),
          ),
        );

        expect(logged.map((r) => r.message), [
          contains('delete failed'),
          contains('unlink denied'),
          contains('temp locked'),
        ]);
      },
    );
  });
}
