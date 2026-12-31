import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/fake_auth_ctrl.dart';
import '../../fakes/fake_translation_capability.dart';
import '_auto_translate_test_harness.dart';

void main() {
  group('AutoTranslateCtrl waiting queue reprioritization', () {
    late AppDatabase db;
    late TranscriptRepository repo;
    late FakeTranslationCapability fake;
    late ProviderContainer container;
    const mediaId = 'media-reprioritize';

    setUp(() async {
      db = AppDatabase(executor: NativeDatabase.memory());
      repo = TranscriptRepository(db);
      fake = FakeTranslationCapability();
      await seedAutoTranslateMedia(
        db,
        mediaId: mediaId,
        durationSeconds: 300,
        lines: List.generate(
          60,
          (i) => TranscriptLine(
            text: 'Line $i',
            startMs: i * 1000,
            durationMs: 1000,
          ),
        ),
      );
    });

    tearDown(() async {
      await flushAutoTranslateMicrotasks();
      container.dispose();
      await db.close();
    });

    test('drops waiting lines far from playback highlight on seek', () async {
      container = createAutoTranslateContainer(
        db: db,
        repo: repo,
        fake: fake,
        authOverride: () => FakeAuthCtrl.signedIn(),
        extraOverrides: [
          transcriptPlaybackHighlightProvider(mediaId)
              .overrideWithValue((cueIndex: 0, wordIndex: null)),
        ],
      );
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);
      container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});

      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.selectAutoTranslate();

      final gates = <Completer<void>>[];
      for (var i = 0; i < 4; i++) {
        gates.add(fake.delayNext());
      }

      ctrl.requestTranslateLine(0);
      ctrl.requestTranslateLine(1);
      await Future<void>.delayed(Duration.zero);
      expect(fake.calls.length, 2);

      ctrl.requestTranslateLine(2);
      ctrl.requestTranslateLine(3);
      ctrl.requestTranslateLine(50);
      await Future<void>.delayed(Duration.zero);

      container.invalidate(transcriptPlaybackHighlightProvider(mediaId));
      container = createAutoTranslateContainer(
        db: db,
        repo: repo,
        fake: fake,
        authOverride: () => FakeAuthCtrl.signedIn(),
        extraOverrides: [
          transcriptPlaybackHighlightProvider(mediaId)
              .overrideWithValue((cueIndex: 50, wordIndex: null)),
        ],
      );
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);
      container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});

      for (final g in gates) {
        g.complete();
      }
      await pumpEventQueue();

      expect(fake.calls, isNot(contains('Line 50')));
    });

    test(
      'starts requestTranslateLine beyond viewport window when a slot is free',
      () async {
        container = createAutoTranslateContainer(
          db: db,
          repo: repo,
          fake: fake,
          authOverride: () => FakeAuthCtrl.signedIn(),
          extraOverrides: [
            transcriptPlaybackHighlightProvider(mediaId)
                .overrideWithValue((cueIndex: 0, wordIndex: null)),
          ],
        );
        await container.read(authCtrlProvider.future);
        await container.read(appPreferencesCtrlProvider.future);
        container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});

        final ctrl = container.read(
          autoTranslateCtrlProvider(mediaId).notifier,
        );
        await ctrl.selectAutoTranslate();

        ctrl.requestTranslateLine(50);
        await fake.waitForCallCount(1);
        await waitForAutoTranslateState(
          container,
          mediaId,
          (s) => s.inFlightIndexes.isEmpty,
        );

        expect(fake.calls, contains('Line 50'));
        final state = container.read(autoTranslateCtrlProvider(mediaId));
        final aiRow = await repo.transcriptRowById(state.aiTranscriptId!);
        expect(repo.linesForRow(aiRow!)[50].text, 'ZH:Line 50');
      },
    );

    test(
      'starts retranslateLine beyond viewport window when a slot is free',
      () async {
        container = createAutoTranslateContainer(
          db: db,
          repo: repo,
          fake: fake,
          authOverride: () => FakeAuthCtrl.signedIn(),
          extraOverrides: [
            transcriptPlaybackHighlightProvider(mediaId)
                .overrideWithValue((cueIndex: 0, wordIndex: null)),
          ],
        );
        await container.read(authCtrlProvider.future);
        await container.read(appPreferencesCtrlProvider.future);
        container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});

        final ctrl = container.read(
          autoTranslateCtrlProvider(mediaId).notifier,
        );
        await ctrl.selectAutoTranslate();

        ctrl.requestTranslateLine(50);
        await fake.waitForCallCount(1);
        await waitForAutoTranslateState(
          container,
          mediaId,
          (s) => s.inFlightIndexes.isEmpty,
        );
        expect(fake.calls, ['Line 50']);

        await ctrl.retranslateLine(50);
        await fake.waitForCallCount(2);
        await waitForAutoTranslateState(
          container,
          mediaId,
          (s) => s.inFlightIndexes.isEmpty,
        );

        expect(fake.calls, ['Line 50', 'Line 50']);
        final state = container.read(autoTranslateCtrlProvider(mediaId));
        final aiRow = await repo.transcriptRowById(state.aiTranscriptId!);
        expect(repo.linesForRow(aiRow!)[50].text, 'ZH:Line 50');
      },
    );
  });

  group('AutoTranslateCtrl disposal flushes pending writes (#810 D1)', () {
    late AppDatabase db;
    late TranscriptRepository repo;
    late FakeTranslationCapability fake;
    late ProviderContainer container;
    const mediaId = 'media-dispose-flush';

    setUp(() async {
      db = AppDatabase(executor: NativeDatabase.memory());
      repo = TranscriptRepository(db);
      fake = FakeTranslationCapability();
      await seedAutoTranslateMedia(db, mediaId: mediaId);

      container = createAutoTranslateContainer(
        db: db,
        repo: repo,
        fake: fake,
        authOverride: () => FakeAuthCtrl.signedIn(),
      );
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);
      container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});

      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.selectAutoTranslate();
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'disposing the controller persists buffered translated lines',
      () async {
        final state = container.read(autoTranslateCtrlProvider(mediaId));
        final aiId = state.aiTranscriptId!;

        final ctrl = container.read(
          autoTranslateCtrlProvider(mediaId).notifier,
        );
        ctrl.requestTranslateLine(0);
        await fake.waitForCallCount(1);
        await waitForAutoTranslateState(
          container,
          mediaId,
          (s) => s.inFlightIndexes.isEmpty,
        );

        final midRow = await db.transcriptDao.getById(aiId);
        expect(repo.linesForRow(midRow!)[0].text, 'ZH:Hello');
        expect(
          ((jsonDecode(midRow.timelineJson) as List).first as Map)['text'],
          '',
        );

        container.dispose();
        await flushAutoTranslateMicrotasks(16);

        final flushedRow = await db.transcriptDao.getById(aiId);
        expect(flushedRow, isNotNull);
        final raw = jsonDecode(flushedRow!.timelineJson) as List<dynamic>;
        expect((raw.first as Map)['text'], 'ZH:Hello');
      },
    );
  });

  group(
    'AutoTranslateCtrl disposal flush spans a repository swap (#810 D1)',
    () {
      const mediaId = 'media-dispose-flush-swap';

      test(
        'disposal flushes every repository the controller wrote through',
        () async {
          final dbA = AppDatabase(executor: NativeDatabase.memory());
          final dbB = AppDatabase(executor: NativeDatabase.memory());
          final fake = FakeTranslationCapability();
          const lines = [
            TranscriptLine(text: 'Hello', startMs: 0, durationMs: 1000),
            TranscriptLine(text: 'World', startMs: 1000, durationMs: 500),
          ];
          await seedAutoTranslateMedia(dbA, mediaId: mediaId, lines: lines);
          await seedAutoTranslateMedia(dbB, mediaId: mediaId, lines: lines);
          addTearDown(dbA.close);
          addTearDown(dbB.close);

          List<Override> overridesFor(AppDatabase db) => [
            appDatabaseProvider.overrideWithValue(db),
            deviceGlobalAppDatabaseProvider.overrideWithValue(db),
            transcriptRepositoryProvider.overrideWith((ref) {
              final repo = TranscriptRepository(ref.watch(appDatabaseProvider));
              ref.onDispose(repo.dispose);
              return repo;
            }),
            translationCapabilityProvider.overrideWithValue(fake),
            authCtrlProvider.overrideWith(() => FakeAuthCtrl.signedIn()),
            appPreferencesCtrlProvider.overrideWith(createZhNativePrefsCtrl),
          ];

          final container = ProviderContainer(overrides: overridesFor(dbA));
          await container.read(authCtrlProvider.future);
          await container.read(appPreferencesCtrlProvider.future);
          container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});

          final ctrl = container.read(
            autoTranslateCtrlProvider(mediaId).notifier,
          );
          await ctrl.selectAutoTranslate();
          final state = container.read(autoTranslateCtrlProvider(mediaId));
          final aiId = state.aiTranscriptId!;
          await seedAutoTranslateAiTrack(
            dbB,
            mediaId: mediaId,
            primaryId: state.primaryTranscriptId!,
            aiId: aiId,
            language: 'zh-CN',
            lines: lines,
          );

          ctrl.requestTranslateLine(0);
          await fake.waitForCallCount(1);
          await waitForAutoTranslateState(
            container,
            mediaId,
            (s) => s.inFlightIndexes.isEmpty,
          );
          final bufferedA = await dbA.transcriptDao.getById(aiId);
          expect(
            ((jsonDecode(bufferedA!.timelineJson) as List).first
                as Map)['text'],
            '',
          );

          container.updateOverrides(overridesFor(dbB));
          ctrl.requestTranslateLine(1);
          await fake.waitForCallCount(2);
          await waitForAutoTranslateState(
            container,
            mediaId,
            (s) => s.inFlightIndexes.isEmpty,
          );
          final bufferedB = await dbB.transcriptDao.getById(aiId);
          expect(
            ((jsonDecode(bufferedB!.timelineJson) as List)[1] as Map)['text'],
            '',
          );

          container.dispose();
          await flushAutoTranslateMicrotasks(16);

          final flushedA = await dbA.transcriptDao.getById(aiId);
          final rawA = jsonDecode(flushedA!.timelineJson) as List<dynamic>;
          expect((rawA[0] as Map)['text'], 'ZH:Hello');
          final flushedB = await dbB.transcriptDao.getById(aiId);
          final rawB = jsonDecode(flushedB!.timelineJson) as List<dynamic>;
          expect((rawB[1] as Map)['text'], 'ZH:World');
        },
      );
    },
  );

  group('AutoTranslateCtrl drain waiting after completion', () {
    late AppDatabase db;
    late TranscriptRepository repo;
    late FakeTranslationCapability fake;
    late ProviderContainer container;
    const mediaId = 'media-drain';

    setUp(() async {
      db = AppDatabase(executor: NativeDatabase.memory());
      repo = TranscriptRepository(db);
      fake = FakeTranslationCapability();
      await seedAutoTranslateMedia(
        db,
        mediaId: mediaId,
        lines: const [
          TranscriptLine(text: 'A', startMs: 0, durationMs: 1000),
          TranscriptLine(text: 'B', startMs: 1000, durationMs: 500),
          TranscriptLine(text: 'C', startMs: 1500, durationMs: 500),
          TranscriptLine(text: 'D', startMs: 2000, durationMs: 500),
        ],
      );

      container = createAutoTranslateContainer(
        db: db,
        repo: repo,
        fake: fake,
        authOverride: () => FakeAuthCtrl.signedIn(),
      );
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);
      container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});

      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.selectAutoTranslate();
    });

    tearDown(() async {
      await flushAutoTranslateMicrotasks();
      container.dispose();
      await db.close();
    });

    test('drains all waiting lines as in-flight slots free up', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      final g0 = fake.delayNext();
      final g1 = fake.delayNext();
      final g2 = fake.delayNext();
      final g3 = fake.delayNext();

      ctrl.requestTranslateLine(0);
      ctrl.requestTranslateLine(1);
      ctrl.requestTranslateLine(2);
      ctrl.requestTranslateLine(3);
      await Future<void>.delayed(Duration.zero);

      expect(fake.calls.length, kAutoTranslateMaxConcurrency);

      g0.complete();
      await fake.waitForCallCount(3);
      expect(fake.calls.length, 3);

      g1.complete();
      await fake.waitForCallCount(4);
      expect(fake.calls.length, 4);

      g2.complete();
      g3.complete();
      final state = await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.inFlightIndexes.isEmpty,
      );
      expect(state.inFlightIndexes, isEmpty);
      expect(fake.calls.length, 4);
    });

    test('skips failed lines when draining waiting queue', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);

      fake.errorToThrow = Exception('fail');
      fake.errorCount = 999;
      final g0 = fake.delayNext();
      final g1 = fake.delayNext();

      ctrl.requestTranslateLine(0);
      ctrl.requestTranslateLine(1);
      await Future<void>.delayed(Duration.zero);

      ctrl.requestTranslateLine(2);
      await Future<void>.delayed(Duration.zero);

      g0.complete();
      g1.complete();
      final state = await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.failedLineIndexes.isNotEmpty,
      );
      expect(state.failedLineIndexes, isNotEmpty);
    });
  });
}
