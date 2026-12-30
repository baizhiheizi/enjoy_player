import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/ai/application/ai_result_cache.dart';
import 'package:enjoy_player/features/ai/domain/ai_kind.dart';
import 'package:enjoy_player/features/ai/domain/models/translation_result.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/application/tier_reconcile_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../../../support/test_path_provider.dart';
import '_craft_entries_test_harness.dart';

void main() {
  test(
    'a failed Mini-Echo assessment surfaces the ASR failure and clears assessing state',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp(
        'craft_echo_assess_test_',
      );
      addTearDown(() => deleteTempDir(root));
      final originalPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = TestPathProvider(root.path);
      addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

      final entry = craftEchoEntry('entry-echo');
      await db.craftEntryDao.insertRow(entry.toRow());

      final tempTake = File(p.join(root.path, 'echo_take.wav'));
      await tempTake.writeAsBytes(buildPcm16Wav(const [1000, -1000, 1000]));

      final container = craftTestContainer(
        db,
        cacheDir: root,
        micFactory: () => MicCaptureSession(
          recorderFactory: () =>
              FakeMicRecorder()..stopResult = () => tempTake.path,
        ),
        assessment: FailingAssessmentCapability(),
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      final model = CraftEntryModel.fromRow(
        (await db.craftEntryDao.getById('entry-echo'))!,
      );

      await ctrl.startMiniEcho(model);
      expect(
        container.read(craftEntriesControllerProvider).recordingEchoEntryId,
        'entry-echo',
      );

      final feedback = await ctrl.stopMiniEchoAndAssess(model);

      expect(feedback, isNull);
      final state = container.read(craftEntriesControllerProvider);
      expect(state.assessingEchoEntryId, isNull);
      expect(state.recordingEchoEntryId, isNull);
      expect(state.failure, isA<CraftAsrFailure>());
      final row = await db.craftEntryDao.getById('entry-echo');
      expect(row!.bestPronunciationScore, isNull);
      expect(row.practiceCount, 0);
    },
  );

  group('Mini-Echo take retention and assessment races', () {
    test(
      'successful Mini-Echo retains the take and persists the full assessment',
      () async {
        final h = await createCraftEchoHarness(
          assessment: SucceedingAssessmentCapability(),
        );

        await h.ctrl.startMiniEcho(h.model);
        final feedback = await h.ctrl.stopMiniEchoAndAssess(h.model);

        expect(feedback, isNotNull);
        expect(feedback!.score, 91);
        expect(feedback.detail, isNotNull);
        expect(feedback.wordScores['tight']?.accuracy, 55);
        expect(feedback.takePath, isNotNull);
        expect(await File(feedback.takePath!).exists(), isTrue);
        expect(feedback.takePath, contains('craft_takes'));
        expect(await h.tempTake.exists(), isFalse);

        final row = await h.db.craftEntryDao.getById('entry-echo');
        expect(row!.bestPronunciationScore, 91);
        expect(row.practiceCount, 1);
        expect(row.lastAssessmentJson, contains('PronScore'));
        expect(row.lastAssessmentVariant, 'natural');
        expect(row.lastTakePath, feedback.takePath);

        final reloaded = CraftEntryModel.fromRow(row);
        final stored = craftStoredMiniEchoFeedback(reloaded);
        expect(stored, isNotNull);
        expect(stored!.detail, isNotNull);
        expect(stored.score, 91);

        final state = h.container.read(craftEntriesControllerProvider);
        expect(miniEchoFeedbackFor(state, reloaded)?.score, 91);
        expect(
          miniEchoFeedbackFor(
            state,
            reloaded.copyWith(activeVariant: CraftVariant.concise),
          ),
          isNull,
        );

        await h.ctrl.switchVariant(reloaded, CraftVariant.concise);
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (h.ctrl.hasViewableAssessmentFor('entry-echo') &&
            DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }
        expect(h.ctrl.hasViewableAssessmentFor('entry-echo'), isFalse);
        expect(h.ctrl.hasTakeFor('entry-echo'), isTrue);
      },
    );

    test(
      'failed assessment still retains the take and can be re-scored later',
      () async {
        final h = await createCraftEchoHarness(
          assessment: FlakyAssessmentCapability(),
        );

        await h.ctrl.startMiniEcho(h.model);
        final failed = await h.ctrl.stopMiniEchoAndAssess(h.model);

        expect(failed, isNull);
        final row = await h.db.craftEntryDao.getById('entry-echo');
        expect(row!.lastAssessmentJson, isNull);
        expect(row.lastTakePath, isNotNull);
        expect(await File(row.lastTakePath!).exists(), isTrue);
        expect(row.practiceCount, 0);

        final rescored = await h.ctrl.assessRetainedTake(h.model);
        expect(rescored?.score, 91);
        final rescoredRow = await h.db.craftEntryDao.getById('entry-echo');
        expect(rescoredRow!.lastAssessmentJson, contains('PronScore'));
        expect(rescoredRow.practiceCount, 1);
      },
    );

    test('a hostile entry id cannot escape the takes directory', () async {
      final h = await createCraftEchoHarness(
        assessment: SucceedingAssessmentCapability(),
        entryId: '../evil',
      );

      await h.ctrl.startMiniEcho(h.model);
      final feedback = await h.ctrl.stopMiniEchoAndAssess(h.model);

      expect(feedback?.takePath, isNotNull);
      final takesDir = p.join(h.root.path, 'craft_takes');
      expect(p.isWithin(takesDir, feedback!.takePath!), isTrue);
      expect(await File(feedback.takePath!).exists(), isTrue);
    });

    test(
      'cancelling a pending Mini-Echo start discards the late start',
      () async {
        final recorder = GatedFakeMicRecorder();
        final h = await createCraftEchoHarness(
          assessment: SucceedingAssessmentCapability(),
          recorder: recorder,
        );

        final startFuture = h.ctrl.startMiniEcho(h.model);
        final started = DateTime.now().add(const Duration(seconds: 5));
        while (recorder.startedPaths.isEmpty &&
            DateTime.now().isBefore(started)) {
          await pumpEventQueue();
        }
        var state = h.container.read(craftEntriesControllerProvider);
        expect(state.startingEchoEntryId, h.model.id);
        expect(craftCaptureActive.value, isTrue);
        expect(recorder.startedPaths, hasLength(1));

        await h.ctrl.startMiniEcho(h.model);
        expect(recorder.startedPaths, hasLength(1));

        await h.ctrl.cancelMiniEcho(h.model.id);
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.startingEchoEntryId, isNull);
        expect(craftCaptureActive.value, isFalse);

        recorder.startGate.complete();
        await startFuture;
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.recordingEchoEntryId, isNull);
        expect(state.startingEchoEntryId, isNull);
        expect(recorder.stopCalls, greaterThanOrEqualTo(1));
      },
    );

    test('an assessment landing after delete does not resurrect', () async {
      final gated = GatedAssessmentCapability();
      final h = await createCraftEchoHarness(assessment: gated);

      await h.ctrl.startMiniEcho(h.model);
      final stopFuture = h.ctrl.stopMiniEchoAndAssess(h.model);
      await pumpEventQueue();
      expect(
        h.container.read(craftEntriesControllerProvider).assessingEchoEntryId,
        h.model.id,
      );

      await h.ctrl.softDeleteEntry(h.model);
      gated.gate.complete(succeedingAssessmentResult());
      final feedback = await stopFuture;

      expect(feedback, isNull);
      final row = await h.db.craftEntryDao.getById('entry-echo');
      expect(row!.deletedAt, isNotNull);
      expect(row.lastAssessmentJson, isNull);
      expect(row.bestPronunciationScore, isNull);
    });

    test('an assessment landing after account switch is discarded', () async {
      final gated = GatedAssessmentCapability();
      final auth = newMutableCraftAuth();
      final h = await createCraftEchoHarness(assessment: gated, auth: auth);

      await h.ctrl.startMiniEcho(h.model);
      final stopFuture = h.ctrl.stopMiniEchoAndAssess(h.model);
      await pumpEventQueue();
      expect(
        h.container.read(craftEntriesControllerProvider).assessingEchoEntryId,
        h.model.id,
      );

      auth.switchTo('u2');
      gated.gate.complete(succeedingAssessmentResult());
      final feedback = await stopFuture;

      expect(feedback, isNull);
      final row = await h.db.craftEntryDao.getById('entry-echo');
      expect(row!.lastAssessmentJson, isNull);
      expect(row.bestPronunciationScore, isNull);
      expect(row.practiceCount, 0);
    });

    test(
      'A-B-A resets billing and lookup state and discards the earlier Craft assessment',
      () async {
        final gated = GatedAssessmentCapability();
        final auth = newMutableCraftAuth();
        final h = await createCraftEchoHarness(assessment: gated, auth: auth);

        final c = h.container;
        c.read(storeIapCtrlProvider);
        final tier = c.read(tierReconcileCtrlProvider.notifier);
        tier.markPurchasePending();
        final cache = c.read(aiTranslationCacheProvider);
        await cache.remember(
          kind: AiKind.translation,
          key: 'a',
          value: const TranslationResult(
            translatedText: 'A',
            targetLanguage: 'en',
          ),
        );
        final session = c.read(accountSessionCtrlProvider);
        await h.ctrl.startMiniEcho(h.model);
        final stopFuture = h.ctrl.stopMiniEchoAndAssess(h.model);
        await pumpEventQueue();
        expect(
          h.container.read(craftEntriesControllerProvider).assessingEchoEntryId,
          h.model.id,
        );

        auth.switchTo('u2');
        expect(session.isCurrent, isFalse);
        expect(tier.hasPendingPurchase, isFalse);
        expect(cache.peek(kind: AiKind.translation, key: 'a'), isNull);
        auth.switchTo('u1');
        expect(c.read(accountSessionCtrlProvider).epoch, session.epoch + 2);
        gated.gate.complete(succeedingAssessmentResult());
        final feedback = await stopFuture;

        expect(feedback, isNull);
        final row = await h.db.craftEntryDao.getById('entry-echo');
        expect(row!.lastAssessmentJson, isNull);
        expect(row.bestPronunciationScore, isNull);
        expect(row.practiceCount, 0);
      },
    );

    test('a failed take keeps its recorded variant for later retry', () async {
      final capability = FlakyAssessmentCapability();
      final h = await createCraftEchoHarness(assessment: capability);

      await h.ctrl.startMiniEcho(h.model);
      final failed = await h.ctrl.stopMiniEchoAndAssess(h.model);
      expect(failed, isNull);

      var row = await h.db.craftEntryDao.getById('entry-echo');
      expect(row!.lastAssessmentVariant, 'natural');
      expect(row.lastTakePath, isNotNull);

      await h.ctrl.switchVariant(
        CraftEntryModel.fromRow(row),
        CraftVariant.concise,
      );
      row = await h.db.craftEntryDao.getById('entry-echo');
      final switched = CraftEntryModel.fromRow(row!);
      final retry = await h.ctrl.assessRetainedTake(switched);
      expect(retry, isNull);
      expect(capability.calls, 1);
    });

    test(
      'restarting Mini-Echo after cancelling a pending start does not kill the new recorder',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_restart_test_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final entry = craftEchoEntry('entry-echo');
        await db.craftEntryDao.insertRow(entry.toRow());
        final gated = GatedFakeMicRecorder();
        final fresh = FakeMicRecorder();
        var micIndex = 0;
        final sessionRecorders = [gated, fresh];

        final container = craftTestContainer(
          db,
          cacheDir: root,
          micFactory: () {
            final assigned = micIndex < sessionRecorders.length
                ? sessionRecorders[micIndex++]
                : FakeMicRecorder();
            var used = false;
            return MicCaptureSession(
              recorderFactory: () {
                if (!used) {
                  used = true;
                  return assigned;
                }
                return FakeMicRecorder();
              },
            );
          },
          assessment: SucceedingAssessmentCapability(),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        final firstStart = ctrl.startMiniEcho(entry);
        while (gated.startedPaths.isEmpty) {
          await pumpEventQueue();
        }
        await ctrl.cancelMiniEcho(entry.id);

        await ctrl.startMiniEcho(entry);
        expect(
          container.read(craftEntriesControllerProvider).recordingEchoEntryId,
          entry.id,
        );
        expect(fresh.stopCalls, 0);

        gated.startGate.complete();
        await firstStart;

        expect(
          container.read(craftEntriesControllerProvider).recordingEchoEntryId,
          entry.id,
        );
        expect(fresh.stopCalls, 0);
        expect(gated.stopCalls, greaterThanOrEqualTo(1));
      },
    );

    test(
      'starting Mini-Echo on another entry is blocked while an assessment is running',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_overlap_test_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final entryA = craftEchoEntry('entry-a');
        final entryB = craftEchoEntry('entry-b');
        await db.craftEntryDao.insertRow(entryA.toRow());
        await db.craftEntryDao.insertRow(entryB.toRow());

        final gatedAssessment = GatedAssessmentCapability();
        final recorder = FakeMicRecorder()
          ..stopResult = () {
            final file = File(p.join(root.path, 'take_a.wav'));
            file.writeAsBytesSync(buildPcm16Wav(const [100, -100]));
            return file.path;
          };

        final container = craftTestContainer(
          db,
          cacheDir: root,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
          assessment: gatedAssessment,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.startMiniEcho(entryA);
        final stopFuture = ctrl.stopMiniEchoAndAssess(entryA);
        await pumpEventQueue();
        expect(
          container.read(craftEntriesControllerProvider).assessingEchoEntryId,
          entryA.id,
        );

        await ctrl.startMiniEcho(entryB);
        var state = container.read(craftEntriesControllerProvider);
        expect(state.recordingEchoEntryId, isNull);
        expect(state.startingEchoEntryId, isNull);
        expect(state.assessingEchoEntryId, entryA.id);

        gatedAssessment.gate.complete(succeedingAssessmentResult());
        await stopFuture;
        state = container.read(craftEntriesControllerProvider);
        expect(state.assessingEchoEntryId, isNull);
      },
    );

    test(
      'gated Mini-Echo restart uses unique temp files so late cancel preserves new take',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_unique_temp_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final entry = craftEchoEntry('entry-echo');
        await db.craftEntryDao.insertRow(entry.toRow());
        final gated = GatedFakeMicRecorder();
        final fresh = FakeMicRecorder();
        String? freshWrittenPath;
        var micIndex = 0;

        final container = craftTestContainer(
          db,
          cacheDir: root,
          micFactory: () {
            final isFirst = micIndex++ == 0;
            final assigned = isFirst ? gated : fresh;
            if (!isFirst) {
              fresh.stopResult = () {
                final path = fresh.startedPaths.single;
                File(path)
                  ..parent.createSync(recursive: true)
                  ..writeAsBytesSync(buildPcm16Wav(const [100, -100]));
                freshWrittenPath = path;
                return path;
              };
            }
            var used = false;
            return MicCaptureSession(
              recorderFactory: () {
                if (!used) {
                  used = true;
                  return assigned;
                }
                return FakeMicRecorder();
              },
            );
          },
          assessment: SucceedingAssessmentCapability(),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        final firstStart = ctrl.startMiniEcho(entry);
        while (gated.startedPaths.isEmpty) {
          await pumpEventQueue();
        }
        final staleTempPath = gated.startedPaths.single;
        gated.stopResult = () {
          File(staleTempPath)
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(buildPcm16Wav(const [1, 2]));
          return staleTempPath;
        };

        await ctrl.cancelMiniEcho(entry.id);
        await ctrl.startMiniEcho(entry);
        expect(fresh.startedPaths.single, isNot(equals(staleTempPath)));

        gated.startGate.complete();
        await firstStart;
        expect(await File(staleTempPath).exists(), isFalse);

        final feedback = await ctrl.stopMiniEchoAndAssess(entry);
        expect(feedback, isNotNull);
        expect(freshWrittenPath, isNotNull);
        expect(await File(feedback!.takePath!).exists(), isTrue);
      },
    );

    test(
      'assessRetainedTake is blocked while another card is recording or stopping',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_retry_race_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final takeB = File(p.join(root.path, 'retained_b.wav'))
          ..writeAsBytesSync(buildPcm16Wav(const [100, -100]));
        final entryA = craftEchoEntry('entry-a');
        final entryB = craftEchoEntry('entry-b').copyWith(
          lastTakePath: takeB.path,
          lastAssessmentVariant: CraftVariant.natural,
        );
        await db.craftEntryDao.insertRow(entryA.toRow());
        await db.craftEntryDao.insertRow(entryB.toRow());

        final stopGate = Completer<void>();
        final recorder = GatedStopFakeMicRecorder(stopGate)
          ..stopResult = () {
            final f = File(p.join(root.path, 'take_a.wav'))
              ..writeAsBytesSync(buildPcm16Wav(const [200, -200]));
            return f.path;
          };
        final assessment = SucceedingAssessmentCapability();

        final container = craftTestContainer(
          db,
          cacheDir: root,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
          assessment: assessment,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.startMiniEcho(entryA);
        expect(await ctrl.assessRetainedTake(entryB), isNull);
        expect(assessment.calls, 0);

        final stopFuture = ctrl.stopMiniEchoAndAssess(entryA);
        await pumpEventQueue();
        expect(
          container.read(craftEntriesControllerProvider).assessingEchoEntryId,
          entryA.id,
        );
        expect(await ctrl.assessRetainedTake(entryB), isNull);

        stopGate.complete();
        final feedback = await stopFuture;
        expect(feedback, isNotNull);
        expect(feedback!.entryId, entryA.id);
        expect(assessment.calls, 1);
      },
    );

    test(
      'account switch during stopMiniEchoAndAssess discards take without copying to new user',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_stop_switch_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final entry = craftEchoEntry('entry-echo');
        await db.craftEntryDao.insertRow(entry.toRow());

        final stopGate = Completer<void>();
        final recorder = GatedStopFakeMicRecorder(stopGate)
          ..stopResult = () {
            final f = File(p.join(root.path, 'temp_u1.wav'))
              ..writeAsBytesSync(buildPcm16Wav(const [100, -100]));
            return f.path;
          };
        final auth = newMutableCraftAuth();
        final assessment = SucceedingAssessmentCapability();

        final container = craftTestContainer(
          db,
          cacheDir: root,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
          assessment: assessment,
          auth: auth,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.startMiniEcho(entry);
        final stopFuture = ctrl.stopMiniEchoAndAssess(entry);
        await pumpEventQueue();

        auth.switchTo('u2');
        stopGate.complete();
        final feedback = await stopFuture;

        expect(feedback, isNull);
        expect(assessment.calls, 0);
        expect(
          Directory(p.join(root.path, 'craft_takes', 'u2')).existsSync(),
          isFalse,
        );
        expect(await File(p.join(root.path, 'temp_u1.wav')).exists(), isFalse);
      },
    );
  });
}
