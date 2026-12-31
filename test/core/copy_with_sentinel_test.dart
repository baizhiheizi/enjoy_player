import 'dart:typed_data';

import 'package:enjoy_player/core/application/app_preferences_state.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_models.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/shadow_reading/domain/echo_region_analysis.dart';
import 'package:enjoy_player/features/share_poster/domain/practice_poster_data.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session_state.dart';
import 'package:enjoy_player/features/vocabulary/domain/media_vocabulary_context.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('AppPreferencesState.copyWith distinguishes omitted from null', () {
    const state = AppPreferencesState(
      locale: Locale('zh', 'CN'),
      learningLanguage: 'en-US',
      nativeLanguage: 'zh-CN',
      themeMode: ThemeMode.dark,
    );

    final kept = state.copyWith(themeMode: ThemeMode.light);
    expect(kept.locale, const Locale('zh', 'CN'));
    expect(kept.learningLanguage, 'en-US');
    expect(kept.nativeLanguage, 'zh-CN');
    expect(kept.themeMode, ThemeMode.light);

    final cleared = state.copyWith(
      locale: null,
      learningLanguage: null,
      nativeLanguage: null,
    );
    expect(cleared.locale, isNull);
    expect(cleared.learningLanguage, isNull);
    expect(cleared.nativeLanguage, isNull);
    expect(cleared.themeMode, ThemeMode.dark);
  });

  test('AsrLongFormAttempt.copyWith distinguishes omitted from null', () {
    final attempt = AsrLongFormAttempt(
      mediaId: 'm1',
      idempotencyKey: 'k1',
      declaredDurationSeconds: 12,
      startedAt: DateTime.utc(2026),
      jobId: 'job-1',
      mediaReference: 'ref-1',
    );

    final kept = attempt.copyWith();
    expect(kept.jobId, 'job-1');
    expect(kept.mediaReference, 'ref-1');

    final cleared = attempt.copyWith(jobId: null, mediaReference: null);
    expect(cleared.jobId, isNull);
    expect(cleared.mediaReference, isNull);
  });

  test('AsrGenerationJob.copyWith distinguishes omitted from null', () {
    final started = DateTime.utc(2026, 1, 1);
    final completed = DateTime.utc(2026, 1, 2);
    final job = AsrGenerationJob(
      mediaId: 'm1',
      language: 'en-US',
      phase: AsrGenerationPhase.success,
      detectedLanguage: 'en',
      progress: 0.75,
      errorMessage: 'err',
      creditsFailure: const CreditsFailure('no credits'),
      startedAt: started,
      completedAt: completed,
      trackId: 't1',
      creditsCharged: 5,
    );

    final kept = job.copyWith(phase: AsrGenerationPhase.error);
    expect(kept.detectedLanguage, 'en');
    expect(kept.progress, 0.75);
    expect(kept.errorMessage, 'err');
    expect(kept.creditsFailure, isNotNull);
    expect(kept.startedAt, started);
    expect(kept.completedAt, completed);
    expect(kept.trackId, 't1');
    expect(kept.creditsCharged, 5);

    final cleared = job.copyWith(
      detectedLanguage: null,
      progress: null,
      errorMessage: null,
      creditsFailure: null,
      startedAt: null,
      completedAt: null,
      trackId: null,
      creditsCharged: null,
    );
    expect(cleared.detectedLanguage, isNull);
    expect(cleared.progress, isNull);
    expect(cleared.errorMessage, isNull);
    expect(cleared.creditsFailure, isNull);
    expect(cleared.startedAt, isNull);
    expect(cleared.completedAt, isNull);
    expect(cleared.trackId, isNull);
    expect(cleared.creditsCharged, isNull);
  });

  test('UserProfile.copyWith distinguishes omitted from null', () {
    const profile = UserProfile(
      id: 'u1',
      email: 'a@b.com',
      name: 'Alice',
      avatarUrl: 'https://example.com/a.png',
      balance: 10.5,
      hasMixin: true,
      mixinId: '12345',
      subscriptionTier: SubscriptionTier.pro,
      subscriptionExpireDate: '2027-01-01',
      locale: 'en-US',
      learningLanguage: 'en-US',
      nativeLanguage: 'zh-CN',
      goal: 30,
      createdAt: '2026-01-01',
    );

    final kept = profile.copyWith(name: 'Bob');
    expect(kept.avatarUrl, 'https://example.com/a.png');
    expect(kept.balance, 10.5);
    expect(kept.hasMixin, isTrue);
    expect(kept.mixinId, '12345');
    expect(kept.subscriptionTier, SubscriptionTier.pro);
    expect(kept.subscriptionExpireDate, '2027-01-01');
    expect(kept.locale, 'en-US');
    expect(kept.learningLanguage, 'en-US');
    expect(kept.nativeLanguage, 'zh-CN');
    expect(kept.goal, 30);
    expect(kept.createdAt, '2026-01-01');

    final cleared = profile.copyWith(
      avatarUrl: null,
      balance: null,
      hasMixin: null,
      mixinId: null,
      subscriptionTier: null,
      subscriptionExpireDate: null,
      locale: null,
      learningLanguage: null,
      nativeLanguage: null,
      goal: null,
      createdAt: null,
    );
    expect(cleared.avatarUrl, isNull);
    expect(cleared.balance, isNull);
    expect(cleared.hasMixin, isNull);
    expect(cleared.mixinId, isNull);
    expect(cleared.subscriptionTier, isNull);
    expect(cleared.subscriptionExpireDate, isNull);
    expect(cleared.locale, isNull);
    expect(cleared.learningLanguage, isNull);
    expect(cleared.nativeLanguage, isNull);
    expect(cleared.goal, isNull);
    expect(cleared.createdAt, isNull);
  });

  test('LookupRequest.copyWith distinguishes omitted from null', () {
    const mediaCtx = MediaVocabularyContext(
      text: 'hello world',
      sourceType: VocabularySourceType.audio,
      sourceId: 'a1',
      locator: MediaLocator(start: 0, duration: 1000),
    );
    const sourceCtx = LookupSourceContext(
      isVideo: false,
      startMs: 100,
      lineText: 'hello world',
    );
    const req = LookupRequest(
      selectedText: 'hello',
      sourceLanguage: 'en',
      targetLanguage: 'zh',
      contextualContext: 'ctx',
      mediaVocabularyContext: mediaCtx,
      sourceContext: sourceCtx,
    );

    final kept = req.copyWith(selectedText: 'world');
    expect(kept.contextualContext, 'ctx');
    expect(kept.mediaVocabularyContext, mediaCtx);
    expect(kept.sourceContext, sourceCtx);

    final cleared = req.copyWith(
      contextualContext: null,
      mediaVocabularyContext: null,
      sourceContext: null,
    );
    expect(cleared.contextualContext, isNull);
    expect(cleared.mediaVocabularyContext, isNull);
    expect(cleared.sourceContext, isNull);
  });

  test('PlaybackSession.copyWith distinguishes omitted from null', () {
    final session = PlaybackSession(
      mediaId: 'm1',
      dexieTargetType: 'Video',
      mediaType: 'video',
      mediaTitle: 'Demo',
      thumbnailUrl: 'file:///thumb.jpg',
      durationSeconds: 100,
      currentTimeSeconds: 10,
      currentSegmentIndex: 1,
      language: 'en-US',
      startedAt: DateTime.utc(2026),
      lastActiveAt: DateTime.utc(2026),
      transcriptId: 'tr-1',
    );

    final kept = session.copyWith(currentSegmentIndex: 2);
    expect(kept.thumbnailUrl, 'file:///thumb.jpg');
    expect(kept.transcriptId, 'tr-1');

    final cleared = session.copyWith(thumbnailUrl: null, transcriptId: null);
    expect(cleared.thumbnailUrl, isNull);
    expect(cleared.transcriptId, isNull);
  });

  test('EchoRegionSeriesPoint.copyWith distinguishes omitted from null', () {
    const point = EchoRegionSeriesPoint(
      t: 1,
      ampRef: 0.5,
      pitchRefHz: 220,
      ampUser: 0.4,
      pitchUserHz: 230,
    );

    final kept = point.copyWith(ampUser: 0.8);
    expect(kept.pitchRefHz, 220);
    expect(kept.pitchUserHz, 230);

    final cleared = point.copyWith(pitchRefHz: null, pitchUserHz: null);
    expect(cleared.pitchRefHz, isNull);
    expect(cleared.pitchUserHz, isNull);
  });

  test('PracticePosterData.copyWith distinguishes omitted from null', () {
    final data = PracticePosterData(
      title: 'Title',
      coverSeed: 'seed',
      isVideo: true,
      echoCoverBytes: Uint8List.fromList([1, 2, 3]),
      takes: 2,
      sentencesPracticed: 1,
      spokenDurationMs: 5000,
    );

    expect(data.copyWith().echoCoverBytes, isNotNull);
    expect(data.copyWith(echoCoverBytes: null).echoCoverBytes, isNull);
  });

  test('SpeechDnaDrill and SpeechDnaRound copyWith clear nullable fields', () {
    const drill = SpeechDnaDrill(
      index: 0,
      sentence: 'Test sentence.',
      completed: true,
      score: 92,
    );
    expect(drill.copyWith(completed: false).score, 92);
    expect(drill.copyWith(score: null).score, isNull);

    final round = SpeechDnaRound(
      id: 'r1',
      targetPhoneme: 'th',
      status: SpeechDnaRoundStatus.completed,
      retestScore: 90,
      delta: 12,
      retestRecordingUrl: 'https://example.com/r.wav',
      completedAt: DateTime.utc(2026),
    );
    final keptRound = round.copyWith(status: SpeechDnaRoundStatus.inProgress);
    expect(keptRound.retestScore, 90);
    expect(keptRound.delta, 12);
    expect(keptRound.retestRecordingUrl, 'https://example.com/r.wav');
    expect(keptRound.completedAt, DateTime.utc(2026));

    final clearedRound = round.copyWith(
      retestScore: null,
      delta: null,
      retestRecordingUrl: null,
      completedAt: null,
    );
    expect(clearedRound.retestScore, isNull);
    expect(clearedRound.delta, isNull);
    expect(clearedRound.retestRecordingUrl, isNull);
    expect(clearedRound.completedAt, isNull);
  });

  test('ReviewSessionState.copyWith distinguishes omitted from null', () {
    const state = ReviewSessionState(queue: [], mediaError: 'play_failed');

    expect(state.copyWith(flipped: true).mediaError, 'play_failed');
    expect(state.copyWith(mediaError: null).mediaError, isNull);
    expect(state.copyWith(clearMediaError: true).mediaError, isNull);
  });
}
