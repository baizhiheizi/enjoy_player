import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/transcript/application/active_transcript_provider.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_controller.dart';
import 'package:enjoy_player/features/transcript/data/transcript_repository.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/fake_auth_ctrl.dart';
import '../../fakes/fake_translation_capability.dart';
import '_auto_translate_test_harness.dart';

void main() {
  group('AutoTranslateCtrl hydration', () {
    late AppDatabase db;
    late TranscriptRepository repo;
    late FakeTranslationCapability fake;
    late ProviderContainer container;
    const mediaId = 'media-hydrate';

    setUp(() {
      db = AppDatabase(executor: NativeDatabase.memory());
      repo = TranscriptRepository(db);
      fake = FakeTranslationCapability();
    });

    tearDown(() async {
      await flushAutoTranslateMicrotasks();
      container.dispose();
      await db.close();
    });

    test('hydrates active state when AI secondary already set', () async {
      const lines = [
        TranscriptLine(text: 'Hello', startMs: 0, durationMs: 1000),
      ];
      final primaryId = await seedAutoTranslateMedia(
        db,
        mediaId: mediaId,
        lines: lines,
      );
      final aiId = enjoyTranscriptId(
        targetType: 'Video',
        targetId: mediaId,
        language: 'zh-CN',
        source: 'ai',
      );
      await seedAutoTranslateAiTrack(
        db,
        mediaId: mediaId,
        primaryId: primaryId,
        aiId: aiId,
        language: 'zh-CN',
        lines: lines,
      );
      await db.echoSessionDao.updateSecondaryTranscriptForTarget(
        'Video',
        mediaId,
        aiId,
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

      container.listen(secondaryTranscriptIdProvider(mediaId), (_, _) {});
      container.listen(activeTranscriptIdProvider(mediaId), (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 100));

      container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final state = container.read(autoTranslateCtrlProvider(mediaId));
      expect(state.status, AutoTranslateStatus.active);
      expect(state.aiTranscriptId, aiId);
      expect(state.primaryTranscriptId, primaryId);
      expect(state.sourceLanguage, 'en');
      expect(state.targetLanguage, 'zh-CN');
    });

    test(
      'late hydration for an older secondary id cannot clobber the newer one',
      () async {
        const lines = [
          TranscriptLine(text: 'Hello', startMs: 0, durationMs: 1000),
        ];
        final primaryId = await seedAutoTranslateMedia(
          db,
          mediaId: mediaId,
          lines: lines,
        );
        final aiZh = enjoyTranscriptId(
          targetType: 'Video',
          targetId: mediaId,
          language: 'zh-CN',
          source: 'ai',
        );
        final aiJa = enjoyTranscriptId(
          targetType: 'Video',
          targetId: mediaId,
          language: 'ja',
          source: 'ai',
        );
        await seedAutoTranslateAiTrack(
          db,
          mediaId: mediaId,
          primaryId: primaryId,
          aiId: aiZh,
          language: 'zh-CN',
          lines: lines,
        );
        await seedAutoTranslateAiTrack(
          db,
          mediaId: mediaId,
          primaryId: primaryId,
          aiId: aiJa,
          language: 'ja',
          lines: lines,
        );

        final gated = GatedTranscriptRepository(db);
        final gateZh = gated.gateRowRead(aiZh);
        final gateJa = gated.gateRowRead(aiJa);

        container = createAutoTranslateContainer(
          db: db,
          repo: gated,
          fake: fake,
          authOverride: () => FakeAuthCtrl.signedIn(),
        );
        await container.read(authCtrlProvider.future);
        await container.read(appPreferencesCtrlProvider.future);
        container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});
        container.listen(secondaryTranscriptIdProvider(mediaId), (_, _) {});

        await db.echoSessionDao.updateSecondaryTranscriptForTarget(
          'Video',
          mediaId,
          aiZh,
        );
        await gated.waitForRowRead(aiZh);

        await db.echoSessionDao.updateSecondaryTranscriptForTarget(
          'Video',
          mediaId,
          aiJa,
        );
        await gated.waitForRowRead(aiJa);

        gateJa.complete();
        await waitForAutoTranslateState(
          container,
          mediaId,
          (state) => state.aiTranscriptId == aiJa,
        );

        gateZh.complete();
        await pumpEventQueue();

        final state = container.read(autoTranslateCtrlProvider(mediaId));
        expect(state.status, AutoTranslateStatus.active);
        expect(state.aiTranscriptId, aiJa);
        expect(state.targetLanguage, 'ja');
        expect(state.primaryTranscriptId, primaryId);
      },
    );

    test('does not hydrate when secondary is not AI source', () async {
      const lines = [
        TranscriptLine(text: 'Hello', startMs: 0, durationMs: 1000),
      ];
      final primaryId = await seedAutoTranslateMedia(
        db,
        mediaId: mediaId,
        lines: lines,
      );
      await db.echoSessionDao.updateSecondaryTranscriptForTarget(
        'Video',
        mediaId,
        primaryId,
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

      container.listen(secondaryTranscriptIdProvider(mediaId), (_, _) {});
      container.listen(activeTranscriptIdProvider(mediaId), (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 100));

      container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final state = container.read(autoTranslateCtrlProvider(mediaId));
      expect(state.status, AutoTranslateStatus.idle);
    });
  });

  group('AutoTranslateCtrl secondary transcript change', () {
    late AppDatabase db;
    late TranscriptRepository repo;
    late FakeTranslationCapability fake;
    late ProviderContainer container;
    const mediaId = 'media-secondary';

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

      container.listen(secondaryTranscriptIdProvider(mediaId), (_, _) {});
      container.listen(activeTranscriptIdProvider(mediaId), (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 100));

      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.selectAutoTranslate();
    });

    tearDown(() async {
      await flushAutoTranslateMicrotasks();
      container.dispose();
      await db.close();
    });

    test(
      'requestTranslateLine bails when secondary is a non-AI track',
      () async {
        final state = container.read(autoTranslateCtrlProvider(mediaId));
        expect(state.status, AutoTranslateStatus.active);

        await db.echoSessionDao.updateSecondaryTranscriptForTarget(
          'Video',
          mediaId,
          'some-other-transcript',
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));

        final ctrl = container.read(
          autoTranslateCtrlProvider(mediaId).notifier,
        );
        ctrl.requestTranslateLine(0);
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(fake.calls, isEmpty);
      },
    );
  });

  group('AutoTranslateCtrl primary changed behavior', () {
    late AppDatabase db;
    late TranscriptRepository repo;
    late FakeTranslationCapability fake;
    late ProviderContainer container;
    const mediaId = 'media-primary-changed';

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
      await flushAutoTranslateMicrotasks();
      container.dispose();
      await db.close();
    });

    test('re-select picks up new primary transcript', () async {
      var state = container.read(autoTranslateCtrlProvider(mediaId));
      expect(state.status, AutoTranslateStatus.active);
      final originalPrimaryId = state.primaryTranscriptId!;

      final now = DateTime.now();
      final newPrimaryId = enjoyTranscriptId(
        targetType: 'Video',
        targetId: mediaId,
        language: 'ja',
        source: 'user',
      );
      const newLines = [
        TranscriptLine(text: 'Konnichiwa', startMs: 0, durationMs: 1000),
        TranscriptLine(text: 'Sekai', startMs: 1000, durationMs: 500),
      ];
      await db.transcriptDao.upsert(
        TranscriptRow(
          id: newPrimaryId,
          targetType: 'Video',
          targetId: mediaId,
          language: 'ja',
          source: 'user',
          timelineJson: jsonEncode(newLines.map((e) => e.toJson()).toList()),
          referenceId: null,
          label: 'Japanese',
          trackIndex: null,
          syncStatus: 'local',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await db.echoSessionDao.updatePrimaryTranscriptForTarget(
        'Video',
        mediaId,
        newPrimaryId,
      );

      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.selectAutoTranslate();

      state = container.read(autoTranslateCtrlProvider(mediaId));
      expect(state.status, AutoTranslateStatus.active);
      expect(state.primaryTranscriptId, isNot(originalPrimaryId));
      expect(state.primaryTranscriptId, newPrimaryId);
    });

    test('blocks with noPrimary when primary is removed', () async {
      var state = container.read(autoTranslateCtrlProvider(mediaId));
      expect(state.status, AutoTranslateStatus.active);

      await db.echoSessionDao.updatePrimaryTranscriptForTarget(
        'Video',
        mediaId,
        null,
      );

      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.selectAutoTranslate();

      state = container.read(autoTranslateCtrlProvider(mediaId));
      expect(state.status, AutoTranslateStatus.blocked);
      expect(state.blockReason, AutoTranslateBlockReason.noPrimary);
    });
  });
}
