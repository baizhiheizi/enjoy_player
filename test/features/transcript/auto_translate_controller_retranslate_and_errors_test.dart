import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_controller.dart';
import 'package:enjoy_player/features/transcript/data/transcript_repository.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/fake_auth_ctrl.dart';
import '../../fakes/fake_translation_capability.dart';
import '_auto_translate_test_harness.dart';

void main() {
  group('AutoTranslateCtrl retranslateLine', () {
    late AppDatabase db;
    late TranscriptRepository repo;
    late FakeTranslationCapability fake;
    late ProviderContainer container;
    const mediaId = 'media-retranslate';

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

    test('no-op when lineIndex is negative', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.retranslateLine(-1);
      await pumpEventQueue();
      expect(fake.calls, isEmpty);
    });

    test('no-op when lineIndex exceeds primary lines length', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.retranslateLine(99);
      await pumpEventQueue();
      expect(fake.calls, isEmpty);
    });

    test('force-refreshes a previously translated line', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);

      ctrl.requestTranslateLine(0);
      await fake.waitForCallCount(1);
      await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.inFlightIndexes.isEmpty,
      );
      expect(fake.calls, ['Hello']);

      final state = container.read(autoTranslateCtrlProvider(mediaId));
      final aiRow = await repo.transcriptRowById(state.aiTranscriptId!);
      expect(repo.linesForRow(aiRow!)[0].text, 'ZH:Hello');

      await ctrl.retranslateLine(0);
      await fake.waitForCallCount(2);
      await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.inFlightIndexes.isEmpty,
      );
      expect(fake.calls, ['Hello', 'Hello']);

      final updatedRow = await repo.transcriptRowById(state.aiTranscriptId!);
      expect(repo.linesForRow(updatedRow!)[0].text, 'ZH:Hello');
    });

    test('removes line from failedLineIndexes before re-translating', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      fake.errorToThrow = Exception('fail');
      fake.errorCount = 999;

      ctrl.requestTranslateLine(0);
      var state = await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.failedLineIndexes.contains(0),
      );
      expect(state.failedLineIndexes, contains(0));

      fake.errorToThrow = null;
      fake.errorCount = 0;
      await ctrl.retranslateLine(0);
      await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => !s.failedLineIndexes.contains(0) && s.inFlightIndexes.isEmpty,
      );

      state = container.read(autoTranslateCtrlProvider(mediaId));
      expect(state.failedLineIndexes, isNot(contains(0)));
    });

    test('clears line text in DB before re-translating', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);

      ctrl.requestTranslateLine(0);
      await fake.waitForCallCount(1);
      await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.inFlightIndexes.isEmpty,
      );

      final state = container.read(autoTranslateCtrlProvider(mediaId));
      final gate = fake.delayNext();

      final future = ctrl.retranslateLine(0);
      await flushAutoTranslateMicrotasks();

      final midRow = await repo.transcriptRowById(state.aiTranscriptId!);
      expect(repo.linesForRow(midRow!)[0].text, '');

      gate.complete();
      await future;
      await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.inFlightIndexes.isEmpty,
      );

      final finalRow = await repo.transcriptRowById(state.aiTranscriptId!);
      expect(repo.linesForRow(finalRow!)[0].text, 'ZH:Hello');
    });
  });

  group('AutoTranslateCtrl _translateLine error handling', () {
    late AppDatabase db;
    late TranscriptRepository repo;
    late FakeTranslationCapability fake;
    late ProviderContainer container;
    const mediaId = 'media-err';

    setUp(() async {
      db = AppDatabase(executor: NativeDatabase.memory());
      repo = TranscriptRepository(db);
      fake = FakeTranslationCapability();
      await seedAutoTranslateMedia(
        db,
        mediaId: mediaId,
        lines: const [
          TranscriptLine(text: 'Hello', startMs: 0, durationMs: 1000),
          TranscriptLine(text: 'World', startMs: 1000, durationMs: 500),
          TranscriptLine(text: '   ', startMs: 1500, durationMs: 500),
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

    test('AuthFailure blocks with auth reason', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      fake.errorToThrow = const AuthFailure('unauthorized');
      fake.errorCount = 999;

      ctrl.requestTranslateLine(0);
      final state = await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.status == AutoTranslateStatus.blocked,
      );
      expect(state.status, AutoTranslateStatus.blocked);
      expect(state.blockReason, AutoTranslateBlockReason.auth);
    });

    test('CreditsFailure blocks with credits reason', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      fake.errorToThrow = const CreditsFailure('no credits');
      fake.errorCount = 999;

      ctrl.requestTranslateLine(0);
      final state = await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.status == AutoTranslateStatus.blocked,
      );
      expect(state.status, AutoTranslateStatus.blocked);
      expect(state.blockReason, AutoTranslateBlockReason.credits);
      expect(state.creditsFailure?.message, 'no credits');
    });

    test('generic error retries then marks line as failed', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      fake.errorToThrow = Exception('network timeout');
      fake.errorCount = 999;

      ctrl.requestTranslateLine(0);
      final state = await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.failedLineIndexes.contains(0),
      );
      expect(state.failedLineIndexes, contains(0));
      expect(state.status, AutoTranslateStatus.active);
      expect(fake.calls.length, kAutoTranslateMaxLineAttempts);
    });

    test('generic error succeeds on retry', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      fake.errorToThrow = Exception('transient');
      fake.errorCount = 1;

      ctrl.requestTranslateLine(0);
      await fake.waitForCallCount(2);
      final state = await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.inFlightIndexes.isEmpty,
      );
      expect(state.failedLineIndexes, isNot(contains(0)));
      expect(fake.calls.length, 2);

      final aiRow = await repo.transcriptRowById(state.aiTranscriptId!);
      expect(repo.linesForRow(aiRow!)[0].text, 'ZH:Hello');
    });

    test('empty plain text line does not call translation API', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);

      ctrl.requestTranslateLine(2);
      await pumpEventQueue();

      expect(fake.calls, isEmpty);
    });

    test('stale AI track blocks with stalePrimary reason', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      final state = container.read(autoTranslateCtrlProvider(mediaId));
      final aiId = state.aiTranscriptId!;

      final aiRow = (await repo.transcriptRowById(aiId))!;
      await db.transcriptDao.upsert(
        aiRow.copyWith(referenceId: const Value('wrong-primary-id')),
      );

      ctrl.requestTranslateLine(0);
      final updated = await waitForAutoTranslateState(
        container,
        mediaId,
        (s) => s.status == AutoTranslateStatus.blocked,
      );
      expect(updated.status, AutoTranslateStatus.blocked);
      expect(updated.blockReason, AutoTranslateBlockReason.stalePrimary);
    });
  });
}
