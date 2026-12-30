import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/temp_dir_cleanup.dart';
import '../helpers/fake_craft_card_audio_engine.dart';
import '_craft_entries_test_harness.dart';

void main() {
  test(
    'daily echo steps through today entries and stops after the last one',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_daily_echo_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final nowLocal = DateTime.now().toLocal();
      final todayStart = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
      final first = craftEchoEntry('entry-d1').copyWith(
        createdAt: todayStart.add(const Duration(seconds: 1)).toUtc(),
        updatedAt: todayStart.add(const Duration(seconds: 1)).toUtc(),
      );
      final second = craftEchoEntry('entry-d2').copyWith(
        createdAt: todayStart.add(const Duration(seconds: 2)).toUtc(),
        updatedAt: todayStart.add(const Duration(seconds: 2)).toUtc(),
      );
      await db.craftEntryDao.insertRow(first.toRow());
      await db.craftEntryDao.insertRow(second.toRow());

      final engine = FakeCraftCardAudioEngine();
      final container = craftTestContainer(
        db,
        cacheDir: tempDir,
        engine: engine,
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      final models = [
        CraftEntryModel.fromRow((await db.craftEntryDao.getById('entry-d1'))!),
        CraftEntryModel.fromRow((await db.craftEntryDao.getById('entry-d2'))!),
      ];

      final firstPlay = engine.played.first;
      await ctrl.startDailyEcho();
      var state = container.read(craftEntriesControllerProvider);
      expect(state.isDailyEchoActive, isTrue);
      expect(state.dailyEchoIds, ['entry-d1', 'entry-d2']);
      expect(state.dailyEchoIndex, 0);
      await awaitCraftPlay(firstPlay);

      final secondPlay = engine.played.first;
      await ctrl.nextDailyEcho(models);
      state = container.read(craftEntriesControllerProvider);
      expect(state.dailyEchoIndex, 1);
      await awaitCraftPlay(secondPlay);
      expect(engine.playedPaths.length, 2);

      await ctrl.nextDailyEcho(models);
      state = container.read(craftEntriesControllerProvider);
      expect(state.isDailyEchoActive, isFalse);
      expect(state.dailyEchoIndex, 0);
    },
  );

  group('Craft playback and focused hotkey actions', () {
    test(
      'focused entry drives toggle play and recording equivalents',
      () async {
        final engine = FakeCraftCardAudioEngine();
        final h = await createCraftEchoHarness(
          assessment: SucceedingAssessmentCapability(),
          engine: engine,
        );

        final play = engine.played.first;
        h.ctrl.focusEntry(h.model.id);
        await h.ctrl.toggleFocusedPlay();
        await awaitCraftPlay(play);
        var state = h.container.read(craftEntriesControllerProvider);
        expect(state.focusedEntryId, h.model.id);
        expect(state.playingEntryId, h.model.id);

        await h.ctrl.toggleFocusedPlay();
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.playingEntryId, isNull);
        expect(engine.pauseCount, 1);
        expect(engine.stopCount, 0);
        expect(engine.isPaused, isTrue);

        await h.ctrl.toggleFocusedPlay();
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.playingEntryId, h.model.id);
        expect(engine.resumeCount, 1);
        expect(engine.playedPaths, hasLength(1));
        expect(engine.isPaused, isFalse);

        await h.ctrl.toggleFocusedPlay();
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.playingEntryId, isNull);
        expect(engine.pauseCount, 2);

        await h.ctrl.toggleFocusedMiniEcho();
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.recordingEchoEntryId, h.model.id);
        expect(craftCaptureActive.value, isTrue);
        expect(engine.stopCount, 1);

        await h.ctrl.cancelMiniEcho(h.model.id);
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.recordingEchoEntryId, isNull);
        expect(craftCaptureActive.value, isFalse);

        final replay = engine.played.first;
        await h.ctrl.toggleFocusedPlay();
        await awaitCraftPlay(replay);
        expect(engine.resumeCount, 1);
        expect(engine.playedPaths, hasLength(2));
      },
    );

    test(
      'toggleFocusedPlay scopes 0.85 speed to the active or paused entry',
      () async {
        final engine = FakeCraftCardAudioEngine();
        final h = await createCraftEchoHarness(engine: engine);
        final entryB = craftEchoEntry('entry-b');
        await h.db.craftEntryDao.insertRow(entryB.toRow());
        final modelB = CraftEntryModel.fromRow(
          (await h.db.craftEntryDao.getById('entry-b'))!,
        );

        final playA = engine.played.first;
        await h.ctrl.togglePlay(h.model, speed: 0.85);
        await awaitCraftPlay(playA);
        expect(
          h.container.read(craftEntriesControllerProvider).playingSpeed,
          0.85,
        );

        await h.ctrl.togglePlay(h.model, speed: 0.85);
        expect(engine.isPaused, isTrue);

        h.ctrl.focusEntry(h.model.id);
        await h.ctrl.toggleFocusedPlay();
        expect(engine.resumeCount, 1);
        expect(engine.playedPaths, hasLength(1));
        expect(
          h.container.read(craftEntriesControllerProvider).playingSpeed,
          0.85,
        );

        await h.ctrl.toggleFocusedPlay();
        expect(engine.isPaused, isTrue);

        final playB = engine.played.first;
        h.ctrl.focusEntry(modelB.id);
        await h.ctrl.toggleFocusedPlay();
        await awaitCraftPlay(playB);
        expect(engine.resumeCount, 1);
        expect(engine.playedPaths, hasLength(2));
        final stateB = h.container.read(craftEntriesControllerProvider);
        expect(stateB.playingEntryId, modelB.id);
        expect(stateB.playingSpeed, 1.0);
      },
    );

    test(
      'soft deleting a paused entry stops playback and clears paused state',
      () async {
        final engine = FakeCraftCardAudioEngine();
        final h = await createCraftEchoHarness(engine: engine);

        final play = engine.played.first;
        await h.ctrl.togglePlay(h.model);
        await awaitCraftPlay(play);
        await h.ctrl.togglePlay(h.model);
        expect(engine.pauseCount, 1);
        expect(engine.stopCount, 0);

        await h.ctrl.softDeleteEntry(h.model);
        expect(engine.stopCount, 1);
        expect(engine.isPaused, isFalse);
      },
    );

    test(
      'toggleTakePlayback plays the retained take and toggles pause',
      () async {
        final preview = FakeTakePreview();
        addTearDown(preview.dispose);
        final h = await createCraftEchoHarness(
          assessment: SucceedingAssessmentCapability(),
          takePreview: preview,
        );

        await h.ctrl.startMiniEcho(h.model);
        await h.ctrl.stopMiniEchoAndAssess(h.model);
        final model = CraftEntryModel.fromRow(
          (await h.db.craftEntryDao.getById('entry-echo'))!,
        );

        await h.ctrl.toggleTakePlayback(model);
        expect(preview.playCalls, 1);
        expect(preview.loadedPath, model.lastTakePath);
        var state = h.container.read(craftEntriesControllerProvider);
        expect(state.playingTakeEntryId, model.id);

        await h.ctrl.toggleTakePlayback(model);
        expect(preview.pauseCalls, 1);
        await pumpEventQueue();
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.playingTakeEntryId, isNull);
      },
    );

    test(
      'active Mini-Echo excludes card, take preview and voice capture',
      () async {
        final h = await createCraftEchoHarness(
          assessment: SucceedingAssessmentCapability(),
        );
        await h.ctrl.startMiniEcho(h.model);
        await h.ctrl.togglePlay(h.model);
        await h.ctrl.toggleTakePlayback(h.model);
        await h.ctrl.startVoiceCapture();
        final current = h.container.read(craftEntriesControllerProvider);
        expect(current.recordingEchoEntryId, h.model.id);
        expect(current.playingEntryId, isNull);
        expect(current.playingTakeEntryId, isNull);
        expect(current.isCapturing, isFalse);
        await h.ctrl.cancelMiniEcho(h.model.id);
      },
    );

    test(
      'sign-out and account switch stop active take playback cleanly',
      () async {
        final preview = FakeTakePreview();
        addTearDown(preview.dispose);
        final auth = newMutableCraftAuth();
        final h = await createCraftEchoHarness(
          assessment: SucceedingAssessmentCapability(),
          takePreview: preview,
          auth: auth,
        );

        await h.ctrl.startMiniEcho(h.model);
        await h.ctrl.stopMiniEchoAndAssess(h.model);
        final model = CraftEntryModel.fromRow(
          (await h.db.craftEntryDao.getById('entry-echo'))!,
        );

        await h.ctrl.toggleTakePlayback(model);
        expect(
          h.container.read(craftEntriesControllerProvider).playingTakeEntryId,
          model.id,
        );
        final initialStops = preview.stopCalls;

        auth.forceSignOut();
        await pumpEventQueue();
        expect(preview.stopCalls, greaterThan(initialStops));
        expect(
          h.container.read(craftEntriesControllerProvider).playingTakeEntryId,
          isNull,
        );
      },
    );
  });
}
