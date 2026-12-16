/// Observable transcript fetch lifecycle for a media item.
library;

import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_failure_reason.dart';
import '../../../core/analytics/analytics_provider.dart';
import '../../../core/application/app_preferences_provider.dart';
import '../../../core/application/single_flight_gate.dart';
import '../../../core/riverpod/async_value_x.dart';
import '../domain/transcript_fetch_status.dart';
import 'transcript_repository_provider.dart';
import 'video_row_for_media_provider.dart';

part 'transcript_fetch_controller.g.dart';

@Riverpod(keepAlive: true)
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

  Future<bool> _alreadyCloudFetched() =>
      ref.read(transcriptRepositoryProvider).isCloudFetchSkippable(mediaId);

  /// Resolves transcripts on media open (primary, sidecar, optional cloud).
  Future<void> resolveOnOpen({required bool signedIn}) async {
    final pending = _gate.pending;
    if (pending != null) {
      await pending;
      return;
    }

    await _gate.run(_resolveOnOpen(signedIn: signedIn));
  }

  /// Re-resolves transcripts after an explicit content-language change,
  /// coalescing behind any in-flight fetch instead of dropping the reload.
  Future<void> resolveAfterLanguageChange({required bool signedIn}) async {
    _pendingLanguageReload = true;
    _pendingLanguageReloadSignedIn = signedIn;
    final pending = _gate.pending;
    if (pending != null) {
      await pending;
      if (!ref.mounted) return;
    }
    await _drainPendingLanguageReload();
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
      await _gate.run(_reloadAfterLanguageChange(signedIn: signedIn));
    }
    final trailing = _gate.pending;
    if (trailing != null) {
      await trailing;
    }
  }

  Future<void> _reloadAfterLanguageChange({required bool signedIn}) async {
    if (signedIn && ref.mounted) {
      state = state.copyWith(
        status: TranscriptFetchStatus.loading,
        clearError: true,
      );
    }

    await _runResolve(
      signedIn: signedIn,
      forceCloud: true,
      bypassCache: false,
      preferVideoLanguagePrimary: true,
    );
  }

  Future<void> _resolveOnOpen({required bool signedIn}) async {
    final shouldShowLoading = signedIn && !await _alreadyCloudFetched();
    if (shouldShowLoading && ref.mounted) {
      state = state.copyWith(
        status: TranscriptFetchStatus.loading,
        clearError: true,
      );
    }

    await _runResolve(signedIn: signedIn, forceCloud: false);
  }

  /// Forces a cloud refresh from the subtitle picker or error retry.
  Future<void> refreshFromCloud({
    required bool signedIn,
    bool bypassCache = false,
  }) async {
    final pending = _gate.pending;
    if (pending != null) {
      await pending;
      return;
    }

    await _gate.run(
      _refreshFromCloud(signedIn: signedIn, bypassCache: bypassCache),
    );
  }

  Future<void> _refreshFromCloud({
    required bool signedIn,
    bool bypassCache = false,
  }) async {
    if (signedIn && ref.mounted) {
      state = state.copyWith(
        status: TranscriptFetchStatus.loading,
        clearError: true,
      );
    }

    await _runResolve(
      signedIn: signedIn,
      forceCloud: true,
      bypassCache: bypassCache,
      analyticsSource: AnalyticsEvents.sourceYoutube,
    );
  }

  Future<void> _runResolve({
    required bool signedIn,
    required bool forceCloud,
    bool bypassCache = false,
    bool preferVideoLanguagePrimary = false,

    /// When set, the transcript-acquisition journey is captured under this
    /// catalog `source` (spec 046). Only deliberate user actions set it —
    /// automatic on-open resolution is not counted.
    String? analyticsSource,
  }) async {
    final analytics = ref.read(analyticsProvider);
    if (analyticsSource != null) {
      analytics.capture(
        AnalyticsEvents.transcriptGenerationRequested,
        properties: AnalyticsEvents.transcriptRequested(
          source: analyticsSource,
        ),
      );
    }
    final repo = ref.read(transcriptRepositoryProvider);
    final prefs = signedIn
        ? ref.read(appPreferencesCtrlProvider).valueOrNull
        : null;
    final nativeLanguage = prefs?.effectiveNativeLanguage;
    final learningLanguage = prefs?.effectiveLearningLanguage;
    try {
      final result = await repo.resolveOnOpen(
        mediaId,
        forceCloud: forceCloud,
        fetchCloud: signedIn,
        bypassCache: bypassCache,
        preferVideoLanguagePrimary: preferVideoLanguagePrimary,
        nativeLanguage: nativeLanguage,
        learningLanguage: learningLanguage,
      );

      if (!ref.mounted) return;
      if (result.detectedLanguage != null) {
        ref.invalidate(videoRowForMediaProvider(mediaId));
      }
      state = TranscriptFetchUiState(
        status: result.uiStatus,
        errorMessage: result.errorMessage,
        detectedLanguage: result.detectedLanguage,
      );
      if (analyticsSource != null &&
          result.uiStatus != TranscriptFetchStatus.error) {
        analytics.capture(
          AnalyticsEvents.transcriptGenerationCompleted,
          properties: AnalyticsEvents.transcriptCompleted(
            source: analyticsSource,
            durationSeconds: 0,
          ),
        );
      }
    } on Object catch (e) {
      if (analyticsSource != null) {
        analytics.capture(
          AnalyticsEvents.transcriptGenerationFailed,
          properties: AnalyticsEvents.transcriptFailed(
            source: analyticsSource,
            reason: analyticsFailureReasonFromObject(e),
          ),
        );
      }
      if (!ref.mounted) return;
      state = TranscriptFetchUiState(
        status: TranscriptFetchStatus.error,
        errorMessage: e.toString(),
      );
    }
  }
}

/// Read-only alias for widgets that only need fetch status.
@riverpod
TranscriptFetchUiState transcriptFetchStatus(Ref ref, String mediaId) {
  return ref.watch(transcriptFetchCtrlProvider(mediaId));
}
