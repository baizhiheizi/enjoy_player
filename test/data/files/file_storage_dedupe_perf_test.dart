@Tags(['perf'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../helpers/temp_dir_cleanup.dart';
import '../../support/test_path_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bench (local only): duplicate ephemeral 16MB import', () async {
    final original = PathProviderPlatform.instance;
    final root = Directory.systemTemp.createTempSync('enjoy_fs_bench_');
    PathProviderPlatform.instance = TestPathProvider(root.path);
    addTearDown(() {
      PathProviderPlatform.instance = original;
      deleteTempDir(root);
    });

    final tmpDir = Directory(p.join(root.path, '.os_tmp'))
      ..createSync(recursive: true);
    final srcPath = p.join(tmpDir.path, 'large.mp4');
    final bytes = Uint8List(16 * 1024 * 1024);
    for (var i = 0; i < bytes.length; i += 4096) {
      bytes[i] = (i >> 12) & 0xff;
    }
    await File(srcPath).writeAsBytes(bytes, flush: true);

    final storage = FileStorage();
    final first = await storage.importOrLinkPickedFile(
      XFile(srcPath, name: 'large.mp4'),
    );

    final sw = Stopwatch()..start();
    final second = await storage.importOrLinkPickedFile(
      XFile(srcPath, name: 'large.mp4'),
    );
    sw.stop();
    expect(second.localPath, first.localPath);
    // ignore: avoid_print
    print('file_storage duplicate 16MB import: ${sw.elapsedMilliseconds}ms');
    expect(sw.elapsedMilliseconds, lessThan(2000));
  }, skip: 'Local-only microbenchmark; run with --run-skipped.');
}
