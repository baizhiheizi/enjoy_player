import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:enjoy_player/data/files/media_duration_probe.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/temp_dir_cleanup.dart';

const String _durationStubScript = r'''#!/bin/sh
echo "  Duration: 00:01:23.45, start: 0.000000, bitrate: 128 kb/s" >&2
exit 1
''';

const String _durationStubBatchScript =
    '@echo off\r\n'
    'echo   Duration: 00:01:23.45, start: 0.000000, bitrate: 128 kb/s 1>&2\r\n'
    'exit /b 1\r\n';

File _writeDurationStub(Directory temp) {
  if (Platform.isWindows) {
    return File('${temp.path}/ffmpeg-duration-stub.cmd')
      ..writeAsStringSync(_durationStubBatchScript);
  }
  final stub = File('${temp.path}/ffmpeg-duration-stub')
    ..writeAsStringSync(_durationStubScript);
  Process.runSync('chmod', <String>['+x', stub.path]);
  return stub;
}

void main() {
  group('patchDurationIfZeroAndEnqueueSync', () {
    late AppDatabase db;
    late MediaRegistry registry;
    late List<(SyncEntityType, String, SyncAction)> syncLog;

    setUp(() {
      db = AppDatabase(executor: NativeDatabase.memory());
      registry = MediaRegistry(db);
      syncLog = <(SyncEntityType, String, SyncAction)>[];
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> enqueue(
      SyncEntityType type,
      String id,
      SyncAction action,
    ) async {
      syncLog.add((type, id, action));
    }

    test('ignores non-positive durations', () async {
      final now = DateTime.now();
      await db.videoDao.insertRow(
        VideoRow(
          id: 'v-nonpos',
          vid: 'v-nonpos',
          provider: 'user',
          title: 'Video',
          durationSeconds: 0,
          language: 'en-US',
          syncStatus: 'synced',
          createdAt: now,
          updatedAt: now,
        ),
      );

      await patchDurationIfZeroAndEnqueueSync(
        registry,
        'v-nonpos',
        0,
        enqueueSync: enqueue,
      );
      await patchDurationIfZeroAndEnqueueSync(
        registry,
        'v-nonpos',
        -5,
        enqueueSync: enqueue,
      );

      expect((await db.videoDao.getById('v-nonpos'))!.durationSeconds, 0);
      expect(syncLog, isEmpty);
    });

    test(
      'patches zero duration and enqueues update only when synced',
      () async {
        final now = DateTime.now();
        await db.videoDao.insertRow(
          VideoRow(
            id: 'v-synced',
            vid: 'v-synced',
            provider: 'youtube',
            title: 'Synced Video',
            durationSeconds: 0,
            language: 'en-US',
            syncStatus: 'synced',
            createdAt: now,
            updatedAt: now,
          ),
        );
        await db.audioDao.insertRow(
          AudioRow(
            id: 'a-pending',
            aid: 'a-pending',
            provider: 'user',
            title: 'Pending Audio',
            durationSeconds: 0,
            language: 'en-US',
            syncStatus: 'pending',
            createdAt: now,
            updatedAt: now,
          ),
        );
        await db.audioDao.insertRow(
          AudioRow(
            id: 'a-blank',
            aid: 'a-blank',
            provider: 'user',
            title: 'Local Audio',
            durationSeconds: 0,
            language: 'en-US',
            syncStatus: '   ',
            createdAt: now,
            updatedAt: now,
          ),
        );

        await patchDurationIfZeroAndEnqueueSync(
          registry,
          'v-synced',
          64,
          enqueueSync: enqueue,
        );
        await patchDurationIfZeroAndEnqueueSync(
          registry,
          'v-synced',
          99,
          enqueueSync: enqueue,
        );
        await patchDurationIfZeroAndEnqueueSync(
          registry,
          'a-pending',
          42,
          enqueueSync: enqueue,
        );
        await patchDurationIfZeroAndEnqueueSync(
          registry,
          'a-blank',
          18,
          enqueueSync: enqueue,
        );
        await patchDurationIfZeroAndEnqueueSync(
          registry,
          'missing',
          10,
          enqueueSync: enqueue,
        );

        expect((await db.videoDao.getById('v-synced'))!.durationSeconds, 64);
        expect((await db.audioDao.getById('a-pending'))!.durationSeconds, 42);
        expect((await db.audioDao.getById('a-blank'))!.durationSeconds, 18);
        expect(syncLog, [
          (SyncEntityType.video, 'v-synced', SyncAction.update),
          (SyncEntityType.audio, 'a-pending', SyncAction.update),
        ]);
      },
    );

    test('patches cleanly when enqueueSync is null', () async {
      final now = DateTime.now();
      await db.audioDao.insertRow(
        AudioRow(
          id: 'a-no-cb',
          aid: 'a-no-cb',
          provider: 'user',
          title: 'No Callback',
          durationSeconds: 0,
          language: 'en-US',
          syncStatus: 'synced',
          createdAt: now,
          updatedAt: now,
        ),
      );

      await patchDurationIfZeroAndEnqueueSync(registry, 'a-no-cb', 55);
      expect((await db.audioDao.getById('a-no-cb'))!.durationSeconds, 55);
    });
  });

  group('probeAndPatchMediaDuration', () {
    late Directory temp;
    late AppDatabase db;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('media_duration_probe_test_');
      final stub = _writeDurationStub(temp);
      FfmpegMediaProbe.debugExecutableOverride = stub.path;
      db = AppDatabase(executor: NativeDatabase.memory());
    });

    tearDown(() async {
      FfmpegMediaProbe.debugExecutableOverride = null;
      FfmpegMediaProbe.debugForceUnavailable = false;
      await db.close();
      deleteTempDir(temp);
    });

    test('probes duration in isolate and enqueues sync update', () async {
      final now = DateTime.now();
      await db.audioDao.insertRow(
        AudioRow(
          id: 'a-probe',
          aid: 'a-probe',
          provider: 'craft',
          title: 'Craft Audio',
          durationSeconds: 0,
          language: 'en-US',
          syncStatus: 'pending',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final syncLog = <(SyncEntityType, String, SyncAction)>[];
      await probeAndPatchMediaDuration(
        db,
        'a-probe',
        '${temp.path}/clip.wav',
        enqueueSync: (type, id, action) async {
          syncLog.add((type, id, action));
        },
      );

      expect((await db.audioDao.getById('a-probe'))!.durationSeconds, 83);
      expect(syncLog, [(SyncEntityType.audio, 'a-probe', SyncAction.update)]);
    });
  }, skip: !FfmpegMediaProbe.usesFfmpegCli ? 'FFmpegKit platform' : false);
}
