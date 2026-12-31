/// Observable transcript fetch lifecycle for a media item.
library;

import 'dart:async';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_failure_reason.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/core/player/player_metadata_patcher.dart';
import 'package:enjoy_player/data/db/video_row_for_media_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'transcript_fetch_controller.g.dart';

@riverpod
class TranscriptFetchCtrl extends _$TranscriptFetchCtrl {
  final SingleFlightGate _gate = SingleFlightGate();
  bool _pendingLanguageReload = false;
  bool _pendingLanguageReloadSignedIn = false;

  @override
  TranscriptFetchUiState build(String mediaId) {
    unawaited(_hydrateFromPersisted());
    return const TranscriptFetchUiState();
  }

  Future<void> _hydrateFromPersisted() async {
    final row = await ref
        .read(transcriptRepositoryProvider)
        .readCloudFetchState(mediaId);
    if (row == null || row.lastStatus == null) return;

    if (!ref.mounted) return;
    state = TranscriptFetchUiState(
      status: TranscriptFetchUiState.fromPersisted(row.lastStatus),
      errorMessage: row.lastError,
    );
  }

  /// Resolves transcripts on media open (primary, sidecar, optional cloud).
  Future<void> resolveOnOpen({required bool signedIn}) =>
      _joinOrRunResolve(signedIn: signedIn, forceCloud: false);

  /// Forces a cloud refresh from the subtitle picker or error retry.
  Future<void> refreshFromCloud({
    required bool signedIn,
    bool bypassCache = false,
  }) => _joinOrRunResolve(
    signedIn: signedIn,
    forceCloud: true,
    bypassCache: bypassCache,
    analyticsSource: AnalyticsEvents.sourceCloudFetch,
  );

  Future<void> _joinOrRunResolve({
    required bool signedIn,
    required bool forceCloud,
    bool bypassCache = false,
    String? analyticsSource,
  }) async {
    final pending = _gate.pending;
    if (pending != null) {
      await pending;
      return;
    }

    final keepAlive = ref.keepAlive();
    try {
      await _gate.run(
        _executeResolve(
          signedIn: signedIn,
          forceCloud: forceCloud,
          bypassCache: bypassCache,
          analyticsSource: analyticsSource,
        ),
      );
    } finally {
      keepAlive.close();
    }
  }

  /// Re-resolves transcripts after an explicit content-language change,
  /// coalescing behind any in-flight fetch instead of dropping the reload.
  Future<void> resolveAfterLanguageChange({required bool signedIn}) async {
    _pendingLanguageReload = true;
    _pendingLanguageReloadSignedIn = signedIn;
    final keepAlive = ref.keepAlive();
    try {
      final pending = _gate.pending;
      if (pending != null) {
        await pending;
        if (!ref.mounted) return;
      }
      await _drainPendingLanguageReload();
    } finally {
      keepAlive.close();
    }
  }

  Future<void> _drainPendingLanguageReload() async {
    while (_pendingLanguageReload && ref.mounted) {
      final existing = _gate.pending;
      if (existing != null) {
        await existing;
        continue;
      }
      final signedIn = _pendingLanguageReloadSignedIn;
      _pendingLanguageReload = false;
      await _gate.run(
        _executeResolve(
          signedIn: signedIn,
          forceCloud: true,
          preferVideoLanguagePrimary: true,
        ),
      );
    }
    final trailing = _gate.pending;
    if (trailing != null) {
      await trailing;
    }
  }

  Future<void> _executeResolve({
    required bool signedIn,
    required bool forceCloud,
    bool bypassCache = false,
    bool preferVideoLanguagePrimary = false,
    String? analyticsSource,
  }) async {
    final repo = ref.read(transcriptRepositoryProvider);
    final fetchCloud =
        signedIn && (forceCloud || !await repo.isCloudFetchSkippable(mediaId));
    if (!ref.mounted) return;
    if (fetchCloud) {
      state = state.copyWith(
        status: TranscriptFetchStatus.loading,
        clearError: true,
      );
    }
    await _runResolve(
      signedIn: signedIn,
      fetchCloud: fetchCloud,
      forceCloud: forceCloud,
      bypassCache: bypassCache,
      preferVideoLanguagePrimary: preferVideoLanguagePrimary,
      analyticsSource: analyticsSource,
    );
  }

  Future<void> _runResolve({
    required bool signedIn,
    required bool fetchCloud,
    required bool forceCloud,
    bool bypassCache = false,
    bool preferVideoLanguagePrimary = false,
    String? analyticsSource,
  }) async {
    final analytics = ref.read(analyticsProvider);
    final taskId = analyticsSource != null ? AnalyticsEvents.newTaskId() : null;
    final stopwatch = analyticsSource != null ? (Stopwatch()..start()) : null;
    var terminalEmitted = false;
    void emitCompleted({required bool hasTracks}) {
      if (analyticsSource == null || terminalEmitted) return;
      terminalEmitted = true;
      stopwatch?.stop();
      final elapsedMs = stopwatch?.elapsedMilliseconds ?? 0;
      analytics.capture(
        AnalyticsEvents.transcriptGenerationCompleted,
        properties: AnalyticsEvents.transcriptCompleted(
          source: analyticsSource,
          durationSeconds: stopwatch?.elapsed.inSeconds ?? 0,
          taskId: taskId,
          durationMs: elapsedMs,
          firstCueReadyMs: hasTracks ? elapsedMs : null,
        ),
      );
    }

    void emitFailed(AnalyticsFailureReason reason) {
      if (analyticsSource == null || terminalEmitted) return;
      terminalEmitted = true;
      stopwatch?.stop();
      analytics.capture(
        AnalyticsEvents.transcriptGenerationFailed,
        properties: AnalyticsEvents.transcriptFailed(
          source: analyticsSource,
          reason: reason,
          taskId: taskId,
          durationMs: stopwatch?.elapsedMilliseconds,
        ),
      );
    }

    if (analyticsSource != null) {
      analytics.capture(
        AnalyticsEvents.transcriptGenerationRequested,
        properties: AnalyticsEvents.transcriptRequested(
          source: analyticsSource,
          taskId: taskId,
        ),
      );
    }
    final repo = ref.read(transcriptRepositoryProvider);
    final prefs = signedIn ? ref.read(appPreferencesCtrlProvider).value : null;
    final nativeLanguage = prefs?.effectiveNativeLanguage;
    final learningLanguage = prefs?.effectiveLearningLanguage;
    try {
      final result = await repo.resolveOnOpen(
        mediaId,
        forceCloud: forceCloud,
        fetchCloud: fetchCloud,
        bypassCache: bypassCache,
        preferVideoLanguagePrimary: preferVideoLanguagePrimary,
        nativeLanguage: nativeLanguage,
        learningLanguage: learningLanguage,
      );

      if (result.uiStatus == TranscriptFetchStatus.error) {
        emitFailed(result.failureReason ?? AnalyticsFailureReason.server);
      } else {
        emitCompleted(hasTracks: result.hasTracks);
      }

      if (!ref.mounted) return;
      final detected = result.detectedLanguage;
      if (detected != null) {
        ref.invalidate(videoRowForMediaProvider(mediaId));
        ref
            .read(playerMetadataPatcherProvider)
            .patchLanguageIfUnknown(mediaId: mediaId, language: detected);
      }
      state = TranscriptFetchUiState(
        status: result.uiStatus,
        errorMessage: result.errorMessage,
        detectedLanguage: detected,
      );
    } on Object catch (e) {
      emitFailed(analyticsFailureReasonFromObject(e));
      if (!ref.mounted) return;
      state = TranscriptFetchUiState(
        status: TranscriptFetchStatus.error,
        errorMessage: e.toString(),
      );
    } finally {
      emitFailed(AnalyticsFailureReason.cancelled);
    }
  }
}

/// Read-only alias for widgets that only need fetch status.
@riverpod
TranscriptFetchUiState transcriptFetchStatus(Ref ref, String mediaId) {
  return ref.watch(transcriptFetchCtrlProvider(mediaId));
}
