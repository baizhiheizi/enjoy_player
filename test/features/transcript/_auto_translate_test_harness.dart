import 'dart:async';
import 'dart:convert';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../../fakes/fake_app_preferences_ctrl.dart';
import '../../fakes/fake_auth_ctrl.dart';
import '../../fakes/fake_translation_capability.dart';

/// Builds a [FakeAppPreferencesCtrl] configured with `zh-CN` native and
/// `en-US` learning languages.
FakeAppPreferencesCtrl createZhNativePrefsCtrl() => FakeAppPreferencesCtrl(
  initial: AppPreferencesState.initial.copyWith(
    nativeLanguage: 'zh-CN',
    learningLanguage: 'en-US',
  ),
);

/// Seeds a video row and, unless [lines] is omitted with [includePrimary]
/// false, its primary transcript row in [db].
Future<String> seedAutoTranslateMedia(
  AppDatabase db, {
  required String mediaId,
  String vid = 'vid12345678',
  String title = 'Test',
  String localUri = '/tmp/test.mp4',
  int durationSeconds = 60,
  String language = 'en',
  String label = 'English',
  List<TranscriptLine>? lines,
  bool includePrimary = true,
}) async {
  final now = DateTime.now();
  await db.videoDao.insertRow(
    VideoRow(
      id: mediaId,
      vid: vid,
      provider: 'user',
      title: title,
      description: null,
      thumbnailUrl: null,
      durationSeconds: durationSeconds,
      language: language,
      source: 'local',
      localUri: localUri,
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
    language: language,
    source: 'user',
  );
  if (!includePrimary) return primaryId;
  final effectiveLines =
      lines ??
      const [
        TranscriptLine(text: 'Hello', startMs: 0, durationMs: 1000),
        TranscriptLine(text: 'World', startMs: 1000, durationMs: 500),
      ];
  await db.transcriptDao.upsert(
    TranscriptRow(
      id: primaryId,
      targetType: 'Video',
      targetId: mediaId,
      language: language,
      source: 'user',
      timelineJson: jsonEncode(effectiveLines.map((e) => e.toJson()).toList()),
      referenceId: null,
      label: label,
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
  return primaryId;
}

/// Seeds an AI skeleton transcript row referencing [primaryId].
Future<void> seedAutoTranslateAiTrack(
  AppDatabase db, {
  required String mediaId,
  required String primaryId,
  required String aiId,
  required String language,
  required List<TranscriptLine> lines,
}) {
  final now = DateTime.now();
  final skeleton = buildAutoTranslateSkeleton(lines);
  return db.transcriptDao.upsert(
    TranscriptRow(
      id: aiId,
      targetType: 'Video',
      targetId: mediaId,
      language: language,
      source: 'ai',
      timelineJson: jsonEncode(skeleton.map((e) => e.toJson()).toList()),
      referenceId: primaryId,
      label: 'Auto translate ($language)',
      trackIndex: null,
      syncStatus: 'local',
      serverUpdatedAt: null,
      createdAt: now,
      updatedAt: now,
    ),
  );
}

/// Creates a [ProviderContainer] wired for [AutoTranslateCtrl] tests.
ProviderContainer createAutoTranslateContainer({
  required AppDatabase db,
  required TranscriptRepository repo,
  required FakeTranslationCapability fake,
  AuthCtrl Function()? authOverride,
  AppPreferencesCtrl Function() prefsOverride = createZhNativePrefsCtrl,
  List<Override> extraOverrides = const [],
}) => ProviderContainer(
  overrides: [
    appDatabaseProvider.overrideWithValue(db),
    deviceGlobalAppDatabaseProvider.overrideWithValue(db),
    transcriptRepositoryProvider.overrideWithValue(repo),
    translationCapabilityProvider.overrideWithValue(fake),
    authCtrlProvider.overrideWith(
      authOverride ?? (() => FakeAuthCtrl.signedIn()),
    ),
    appPreferencesCtrlProvider.overrideWith(prefsOverride),
    ...extraOverrides,
  ],
);

/// Yields [turns] zero-duration event-loop turns so pending microtasks settle.
Future<void> flushAutoTranslateMicrotasks([int turns = 8]) async {
  for (var i = 0; i < turns; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// [TranscriptRepository] allowing callers to pause and await reads of
/// specific transcript IDs without polling.
class GatedTranscriptRepository extends TranscriptRepository {
  GatedTranscriptRepository(super.db);

  final List<String> rowReads = <String>[];
  final Map<String, Completer<void>> _rowGates = <String, Completer<void>>{};
  final Map<String, Completer<void>> _rowReadWaiters =
      <String, Completer<void>>{};

  /// Gates subsequent [transcriptRowById] reads for [transcriptId] until the
  /// returned [Completer] completes.
  Completer<void> gateRowRead(String transcriptId) {
    final gate = Completer<void>();
    _rowGates[transcriptId] = gate;
    return gate;
  }

  /// Resolves immediately once [transcriptRowById] has been entered for
  /// [transcriptId], failing if [timeout] elapses first.
  Future<void> waitForRowRead(
    String transcriptId, {
    Duration timeout = const Duration(seconds: 2),
  }) {
    if (rowReads.contains(transcriptId)) {
      return Future<void>.value();
    }
    final waiter = _rowReadWaiters.putIfAbsent(
      transcriptId,
      Completer<void>.new,
    );
    return waiter.future.timeout(timeout);
  }

  @override
  Future<TranscriptRow?> transcriptRowById(String transcriptId) async {
    rowReads.add(transcriptId);
    final waiter = _rowReadWaiters.remove(transcriptId);
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete();
    }
    final gate = _rowGates[transcriptId];
    if (gate != null) {
      await gate.future;
    }
    return super.transcriptRowById(transcriptId);
  }
}

/// Waits for `autoTranslateCtrlProvider(mediaId)` to satisfy [condition] via
/// Riverpod change notifications rather than polling.
Future<AutoTranslateUiState> waitForAutoTranslateState(
  ProviderContainer container,
  String mediaId,
  bool Function(AutoTranslateUiState state) condition, {
  Duration timeout = const Duration(seconds: 2),
}) async {
  final current = container.read(autoTranslateCtrlProvider(mediaId));
  if (condition(current)) return current;
  final completer = Completer<AutoTranslateUiState>();
  final sub = container.listen<AutoTranslateUiState>(
    autoTranslateCtrlProvider(mediaId),
    (_, next) {
      if (!completer.isCompleted && condition(next)) {
        completer.complete(next);
      }
    },
  );
  try {
    return await completer.future.timeout(timeout);
  } finally {
    sub.close();
  }
}
