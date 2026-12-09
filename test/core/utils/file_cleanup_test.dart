import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;
  late List<LogRecord> records;
  late StreamSubscription<LogRecord> subscription;
  late Level previousRootLevel;
  final log = logNamed('test.file_cleanup');

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('file_cleanup_test_');
    previousRootLevel = Logger.root.level;
    Logger.root.level = Level.ALL;
    records = [];
    subscription = Logger.root.onRecord.listen(records.add);
  });

  tearDown(() async {
    await subscription.cancel();
    Logger.root.level = previousRootLevel;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('deletes an existing file', () async {
    final file = File(p.join(tempDir.path, 'take.wav'));
    await file.writeAsBytes([1, 2, 3]);

    await deleteFileIfExists(file.path, log: log);

    expect(await file.exists(), isFalse);
    expect(records, isEmpty);
  });

  test('is a no-op for null, empty, and missing paths', () async {
    await deleteFileIfExists(null, log: log);
    await deleteFileIfExists('', log: log);
    await deleteFileIfExists(p.join(tempDir.path, 'absent.wav'), log: log);

    expect(records, isEmpty);
  });

  test(
    'logs a delete failure at fine level instead of propagating it',
    () async {
      final locked = Directory(p.join(tempDir.path, 'locked'));
      await locked.create();
      final file = File(p.join(locked.path, 'take.wav'));
      await file.writeAsBytes([1, 2, 3]);
      await Process.run('chmod', ['555', locked.path]);
      addTearDown(() async {
        await Process.run('chmod', ['755', locked.path]);
      });

      await deleteFileIfExists(file.path, log: log);

      expect(await file.exists(), isTrue);
      expect(records, hasLength(1));
      expect(records.single.level, Level.FINE);
      expect(records.single.message, contains(file.path));
      expect(records.single.loggerName, 'test.file_cleanup');
    },
    skip: Platform.isWindows ? 'needs POSIX directory permissions' : null,
  );
}
