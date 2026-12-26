import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/translation_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/translation_result.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 't@example.com', name: 'Test'),
  );
}

class _ZhNativePrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => AppPreferencesState.initial
      .copyWith(nativeLanguage: 'zh-CN', learningLanguage: 'en-US');
}

class _GatedNullPrimaryRepository extends TranscriptRepository {
  _GatedNullPrimaryRepository(super.db);

  final Completer<void> entered = Completer<void>();
  final Completer<void> release = Completer<void>();

  @override
  Future<TranscriptRow?> primaryTranscriptRowForMedia(String mediaId) async {
    if (!entered.isCompleted) entered.complete();
    await release.future;
    return null;
  }
}

class _FlushCountingRepository extends TranscriptRepository {
  _FlushCountingRepository(super.db);

  int flushCalls = 0;

  @override
  Future<void> flushAutoTranslateWrites() async {
    flushCalls++;
    await super.flushAutoTranslateWrites();
  }
}

class _GatedTranslation implements TranslationCapability {
  final List<String> calls = <String>[];
  final Map<String, Completer<TranslationResult>> gates =
      <String, Completer<TranslationResult>>{};

  Completer<TranslationResult> gate(String text) =>
      gates.putIfAbsent(text, Completer<TranslationResult>.new);

  @override
  Future<TranslationResult> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
    bool? forceRefresh,
  }) {
    calls.add(text);
    final pending = gates[text];
    if (pending != null) return pending.future;
    return Future.value(
      TranslationResult(
        translatedText: 'ZH:$text',
        sourceLanguage: sourceLanguage,
        targetLanguage: targetLanguage,
      ),
    );
  }
}

Future<void> _seedPrimary(
  AppDatabase db, {
  required String mediaId,
  required List<TranscriptLine> lines,
}) async {
  final now = DateTime.now();
  await db.videoDao.insertRow(
    VideoRow(
      id: mediaId,
      vid: 'vid12345678',
      provider: 'user',
      title: 'Test',
      description: null,
      thumbnailUrl: null,
      durationSeconds: 60,
      language: 'en',
      source: 'local',
      localUri: '/tmp/test.mp4',
      md5: null,
      size: null,
      mediaUrl: null,
      syncStatus: null,
      serverUpdatedAt: null,
      createdAt: now,
      updatedAt: now,
    ),
  );
  final primaryId = enjoyTranscriptId(
    targetType: 'Video',
    targetId: mediaId,
    language: 'en',
    source: 'user',
  );
  await db.transcriptDao.upsert(
    TranscriptRow(
      id: primaryId,
      targetType: 'Video',
      targetId: mediaId,
      language: 'en',
      source: 'user',
      timelineJson: jsonEncode(lines.map((e) => e.toJson()).toList()),
      referenceId: null,
      label: 'English',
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
    primaryId,
  );
}

void main() {
  test(
    'selectAutoTranslate returns cleanly if disposed before blockReason',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final repo = _GatedNullPrimaryRepository(db);
      const mediaId = 'media-dispose-block';
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          transcriptRepositoryProvider.overrideWithValue(repo),
          translationCapabilityProvider.overrideWithValue(_GatedTranslation()),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          appPreferencesCtrlProvider.overrideWith(_ZhNativePrefsCtrl.new),
        ],
      );
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);
      container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});

      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      final selectFuture = ctrl.selectAutoTranslate();
      await repo.entered.future;

      container.dispose();
      repo.release.complete();
      await expectLater(selectFuture, completes);
    },
  );

  test(
    'entering blocked state clears queued waiting lines without draining them',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final repo = TranscriptRepository(db);
      final translation = _GatedTranslation();
      const mediaId = 'media-block-clears-queue';
      final lines = List.generate(
        6,
        (i) => TranscriptLine(text: 'L$i', startMs: i * 1000, durationMs: 900),
      );
      await _seedPrimary(db, mediaId: mediaId, lines: lines);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          transcriptRepositoryProvider.overrideWithValue(repo),
          translationCapabilityProvider.overrideWithValue(translation),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          appPreferencesCtrlProvider.overrideWith(_ZhNativePrefsCtrl.new),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);
      container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});

      final ctrl = container.read(autoTranslateCtrlProvider(mediaId).notifier);
      await ctrl.selectAutoTranslate();
      final g0 = translation.gate('L0');
      final g1 = translation.gate('L1');

      for (var i = 0; i < lines.length; i++) {
        ctrl.requestTranslateLine(i);
      }
      await pumpEventQueue();
      expect(translation.calls, hasLength(kAutoTranslateMaxConcurrency));

      g0.completeError(const AuthFailure('expired'));
      await pumpEventQueue();
      expect(
        container.read(autoTranslateCtrlProvider(mediaId)).status,
        AutoTranslateStatus.blocked,
      );

      g1.complete(
        const TranslationResult(
          translatedText: 'ZH:L1',
          sourceLanguage: 'en',
          targetLanguage: 'zh-CN',
        ),
      );
      await pumpEventQueue();

      expect(translation.calls, hasLength(kAutoTranslateMaxConcurrency));
    },
  );

  test(
    'build resets _lastRepo so invalidate re-registers dispose flush',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final repo1 = _FlushCountingRepository(db);
      final repo2 = _FlushCountingRepository(db);
      const mediaId = 'media-last-repo-reset';
      await _seedPrimary(
        db,
        mediaId: mediaId,
        lines: const [
          TranscriptLine(text: 'Hello', startMs: 0, durationMs: 1000),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          transcriptRepositoryProvider.overrideWithValue(repo1),
          translationCapabilityProvider.overrideWithValue(_GatedTranslation()),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          appPreferencesCtrlProvider.overrideWith(_ZhNativePrefsCtrl.new),
        ],
      );
      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);
      container.listen(autoTranslateCtrlProvider(mediaId), (_, _) {});

      await container
          .read(autoTranslateCtrlProvider(mediaId).notifier)
          .selectAutoTranslate();

      container.updateOverrides([
        appDatabaseProvider.overrideWithValue(db),
        deviceGlobalAppDatabaseProvider.overrideWithValue(db),
        transcriptRepositoryProvider.overrideWithValue(repo2),
        translationCapabilityProvider.overrideWithValue(_GatedTranslation()),
        authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
        appPreferencesCtrlProvider.overrideWith(_ZhNativePrefsCtrl.new),
      ]);
      container.invalidate(autoTranslateCtrlProvider(mediaId));
      await container
          .read(autoTranslateCtrlProvider(mediaId).notifier)
          .selectAutoTranslate();

      container.dispose();
      await pumpEventQueue();
      expect(repo2.flushCalls, greaterThanOrEqualTo(1));
    },
  );
}
