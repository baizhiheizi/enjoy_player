@Tags(['perf'])
library;

import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/playback_session_persister.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingInterceptor extends QueryInterceptor {
  int selects = 0;
  int inserts = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    selects++;
    return super.runSelect(executor, statement, args);
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    inserts++;
    return super.runInsert(executor, statement, args);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _CountingInterceptor interceptor;
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    interceptor = _CountingInterceptor();
    db = AppDatabase(
      executor: NativeDatabase.memory().interceptWith(interceptor),
    );
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  PlaybackSession sessionFor(
    String mediaId, {
    double currentTimeSeconds = 12.4,
    int currentSegmentIndex = 2,
  }) {
    final now = DateTime.utc(2026, 7, 9);
    return PlaybackSession(
      mediaId: mediaId,
      dexieTargetType: 'Audio',
      mediaType: 'audio',
      mediaTitle: 'Persister perf',
      durationSeconds: 120,
      currentTimeSeconds: currentTimeSeconds,
      currentSegmentIndex: currentSegmentIndex,
      language: 'en',
      startedAt: now,
      lastActiveAt: now,
    );
  }

  test(
    'skips duplicate no-op flushes, preserves transcriptId, and resets on cancel',
    () async {
      const mediaId = 'persister-media';
      final persister = container.read(playbackSessionPersisterProvider);

      await persister.writeNow(
        mediaId: mediaId,
        dexieTargetType: 'Audio',
        session: sessionFor(mediaId, currentTimeSeconds: 12.4),
      );
      expect(interceptor.inserts, 2);

      await db.echoSessionDao.updatePrimaryTranscriptForTarget(
        'Audio',
        mediaId,
        'tr-primary-1',
      );
      final selectsBeforeDup = interceptor.selects;
      final insertsBeforeDup = interceptor.inserts;

      await persister.writeNow(
        mediaId: mediaId,
        dexieTargetType: 'Audio',
        session: sessionFor(mediaId, currentTimeSeconds: 12.4),
      );
      expect(interceptor.selects, selectsBeforeDup);
      expect(interceptor.inserts, insertsBeforeDup);

      persister.schedule(
        mediaId: mediaId,
        dexieTargetType: 'Audio',
        session: sessionFor(mediaId, currentTimeSeconds: 12.4),
      );
      await persister.flush(
        mediaId: mediaId,
        dexieTargetType: 'Audio',
        session: sessionFor(mediaId, currentTimeSeconds: 12.4),
      );
      expect(interceptor.selects, selectsBeforeDup);
      expect(interceptor.inserts, insertsBeforeDup);

      await persister.writeNow(
        mediaId: mediaId,
        dexieTargetType: 'Audio',
        session: sessionFor(mediaId, currentTimeSeconds: 15.0),
      );
      expect(interceptor.inserts, insertsBeforeDup + 1);
      final afterTimeRow = await db.echoSessionDao.getLatestForTarget(
        'Audio',
        mediaId,
      );
      expect(afterTimeRow?.transcriptId, 'tr-primary-1');
      expect(afterTimeRow?.currentTimeMs, 15000);

      final insertsBeforeEcho = interceptor.inserts;
      container
          .read(echoModeProvider.notifier)
          .activate(
            startLineIndex: 1,
            endLineIndex: 1,
            startTimeSeconds: 10.0,
            endTimeSeconds: 16.0,
          );
      await persister.writeNow(
        mediaId: mediaId,
        dexieTargetType: 'Audio',
        session: sessionFor(mediaId, currentTimeSeconds: 15.0),
      );
      expect(interceptor.inserts, insertsBeforeEcho + 1);
      final afterEchoRow = await db.echoSessionDao.getLatestForTarget(
        'Audio',
        mediaId,
      );
      expect(afterEchoRow?.echoActive, isTrue);

      final insertsBeforeBlur = interceptor.inserts;
      container.read(transcriptBlurModeProvider.notifier).activate();
      await persister.writeNow(
        mediaId: mediaId,
        dexieTargetType: 'Audio',
        session: sessionFor(mediaId, currentTimeSeconds: 15.0),
      );
      expect(interceptor.inserts, insertsBeforeBlur + 1);
      final afterBlurRow = await db.echoSessionDao.getLatestForTarget(
        'Audio',
        mediaId,
      );
      expect(afterBlurRow?.blurActive, isTrue);

      final insertsBeforeCancel = interceptor.inserts;
      persister.cancel();
      await persister.writeNow(
        mediaId: mediaId,
        dexieTargetType: 'Audio',
        session: sessionFor(mediaId, currentTimeSeconds: 15.0),
      );
      expect(interceptor.inserts, insertsBeforeCancel + 1);
    },
  );
}
