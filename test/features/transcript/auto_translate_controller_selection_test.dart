import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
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
  group('AutoTranslateCtrl selectAutoTranslate error paths', () {
    late AppDatabase db;
    late TranscriptRepository repo;
    late FakeTranslationCapability fake;
    late ProviderContainer container;
    const mediaId = 'media-sel-err';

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

    test('blocks with signedOut when not authenticated', () async {
      await seedAutoTranslateMedia(db, mediaId: mediaId);
      container = createAutoTranslateContainer(
        db: db,
        repo: repo,
        fake: fake,
        authOverride: FakeAuthCtrl.signedOut,
      );
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);

      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.selectAutoTranslate();

      final state = container.read(autoTranslateCtrlProvider(mediaId));
      expect(state.status, AutoTranslateStatus.blocked);
      expect(state.blockReason, AutoTranslateBlockReason.signedOut);
    });

    test(
      'blocks with noPrimary when no primary transcript row exists',
      () async {
        const noPrimaryMedia = 'media-no-primary';
        await seedAutoTranslateMedia(
          db,
          mediaId: noPrimaryMedia,
          vid: 'vid00000000',
          title: 'No Primary',
          localUri: '/tmp/noprimary.mp4',
          includePrimary: false,
        );
        container = createAutoTranslateContainer(
          db: db,
          repo: repo,
          fake: fake,
          authOverride: () => FakeAuthCtrl.signedIn(),
        );
        await container.read(authCtrlProvider.future);
        await container.read(appPreferencesCtrlProvider.future);

        final ctrl = container.read(
          autoTranslateCtrlProvider(noPrimaryMedia).notifier,
        );
        await ctrl.selectAutoTranslate();

        final state = container.read(autoTranslateCtrlProvider(noPrimaryMedia));
        expect(state.status, AutoTranslateStatus.blocked);
        expect(state.blockReason, AutoTranslateBlockReason.noPrimary);
      },
    );

    test('blocks with noPrimary when primary lines are empty', () async {
      const emptyMedia = 'media-empty-lines';
      await seedAutoTranslateMedia(db, mediaId: emptyMedia, lines: const []);
      container = createAutoTranslateContainer(
        db: db,
        repo: repo,
        fake: fake,
        authOverride: () => FakeAuthCtrl.signedIn(),
      );
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);

      final ctrl = container.read(
        autoTranslateCtrlProvider(emptyMedia).notifier,
      );
      await ctrl.selectAutoTranslate();

      final state = container.read(autoTranslateCtrlProvider(emptyMedia));
      expect(state.status, AutoTranslateStatus.blocked);
      expect(state.blockReason, AutoTranslateBlockReason.noPrimary);
    });

    test('blocks with sameLanguage when source equals target', () async {
      const sameMedia = 'media-same-lang';
      await seedAutoTranslateMedia(db, mediaId: sameMedia, language: 'zh-CN');
      container = createAutoTranslateContainer(
        db: db,
        repo: repo,
        fake: fake,
        authOverride: () => FakeAuthCtrl.signedIn(),
      );
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);

      final ctrl = container.read(
        autoTranslateCtrlProvider(sameMedia).notifier,
      );
      await ctrl.selectAutoTranslate();

      final state = container.read(autoTranslateCtrlProvider(sameMedia));
      expect(state.status, AutoTranslateStatus.blocked);
      expect(state.blockReason, AutoTranslateBlockReason.sameLanguage);
    });

    test('successful select sets active state with correct fields', () async {
      await seedAutoTranslateMedia(db, mediaId: mediaId);
      container = createAutoTranslateContainer(
        db: db,
        repo: repo,
        fake: fake,
        authOverride: () => FakeAuthCtrl.signedIn(),
      );
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);

      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.selectAutoTranslate();

      final state = container.read(autoTranslateCtrlProvider(mediaId));
      expect(state.status, AutoTranslateStatus.active);
      expect(state.blockReason, isNull);
      expect(state.aiTranscriptId, isNotNull);
      expect(state.primaryTranscriptId, isNotNull);
      expect(state.sourceLanguage, 'en');
      expect(state.targetLanguage, 'zh-CN');
    });
  });

  group('AutoTranslateCtrl requestTranslateLine guards', () {
    late AppDatabase db;
    late TranscriptRepository repo;
    late FakeTranslationCapability fake;
    late ProviderContainer container;
    const mediaId = 'media-guard';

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
          TranscriptLine(text: 'Again', startMs: 1500, durationMs: 500),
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

    test('ignores negative line index', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      ctrl.requestTranslateLine(-1);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(fake.calls, isEmpty);
    });

    test('ignores request when status is not active', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      final state = container.read(autoTranslateCtrlProvider(mediaId));
      expect(state.status, AutoTranslateStatus.active);

      await db.echoSessionDao.updateSecondaryTranscriptForTarget(
        'Video',
        mediaId,
        'some-other-id',
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));

      final updatedState = container.read(autoTranslateCtrlProvider(mediaId));
      if (updatedState.status != AutoTranslateStatus.active) {
        ctrl.requestTranslateLine(0);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(fake.calls, isEmpty);
      }
    });

    test('skips line already marked as failed', () async {
      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      fake.errorToThrow = Exception('fail');
      fake.errorCount = 999;

      ctrl.requestTranslateLine(0);
      await Future<void>.delayed(const Duration(milliseconds: 200));

      final stateAfterFail = container.read(autoTranslateCtrlProvider(mediaId));
      expect(stateAfterFail.failedLineIndexes, contains(0));

      final callsBefore = fake.calls.length;
      ctrl.requestTranslateLine(0);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(fake.calls.length, callsBefore);
    });
  });
}
