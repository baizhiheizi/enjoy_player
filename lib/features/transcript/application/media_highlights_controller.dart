/// State and orchestration for the inline transcript Highlights view.
library;

import 'dart:async';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_ffmpeg_runner.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_service.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_alignment.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_rebase.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

export 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart'
    show MediaHighlightItem;

final _log = logNamed('transcript.highlights');

@immutable
final class MediaHighlightsState {
  const MediaHighlightsState({
    this.isOpen = false,
    this.isLoading = false,
    this.hasError = false,
    this.requiresSignIn = false,
    this.response,
    this.batchIndex = 0,
    this.selectedIds = const <String>{},
    this.isSavingClip = false,
  });

  final bool isOpen;
  final bool isLoading;
  final bool hasError;
  final bool requiresSignIn;
  final MediaHighlightsResponse? response;
  final int batchIndex;
  final Set<String> selectedIds;
  final bool isSavingClip;

  List<List<MediaHighlightItem>> get batches =>
      response?.groups ?? const <List<MediaHighlightItem>>[];

  int get batchCount => batches.length;

  List<MediaHighlightItem> get currentBatch {
    if (batches.isEmpty) return const [];
    final safeIndex = batchIndex % batches.length;
    return batches[safeIndex];
  }

  int get displayBatchNumber =>
      batches.isEmpty ? 0 : (batchIndex % batches.length) + 1;

  List<MediaHighlightItem> get selectedItems {
    final res = response;
    if (res == null || selectedIds.isEmpty) return const [];
    return [
      for (final item in res.allItems)
        if (selectedIds.contains(item.id)) item,
    ];
  }

  MediaHighlightsState copyWith({
    bool? isOpen,
    bool? isLoading,
    bool? hasError,
    bool? requiresSignIn,
    MediaHighlightsResponse? response,
    bool clearResponse = false,
    int? batchIndex,
    Set<String>? selectedIds,
    bool? isSavingClip,
  }) => MediaHighlightsState(
    isOpen: isOpen ?? this.isOpen,
    isLoading: isLoading ?? this.isLoading,
    hasError: hasError ?? this.hasError,
    requiresSignIn: requiresSignIn ?? this.requiresSignIn,
    response: clearResponse ? null : (response ?? this.response),
    batchIndex: batchIndex ?? this.batchIndex,
    selectedIds: selectedIds ?? this.selectedIds,
    isSavingClip: isSavingClip ?? this.isSavingClip,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaHighlightsState &&
          other.isOpen == isOpen &&
          other.isLoading == isLoading &&
          other.hasError == hasError &&
          other.requiresSignIn == requiresSignIn &&
          other.response == response &&
          other.batchIndex == batchIndex &&
          setEquals(other.selectedIds, selectedIds) &&
          other.isSavingClip == isSavingClip;

  @override
  int get hashCode => Object.hash(
    isOpen,
    isLoading,
    hasError,
    requiresSignIn,
    response,
    batchIndex,
    Object.hashAllUnordered(selectedIds),
    isSavingClip,
  );
}

final mediaHighlightsCtrlProvider = NotifierProvider.autoDispose
    .family<MediaHighlightsCtrl, MediaHighlightsState, String>(
      MediaHighlightsCtrl.new,
    );

class MediaHighlightsCtrl extends Notifier<MediaHighlightsState> {
  MediaHighlightsCtrl(this.mediaId);

  final String mediaId;
  int _requestGen = 0;

  @override
  MediaHighlightsState build() {
    ref.onDispose(() => _requestGen++);
    return const MediaHighlightsState();
  }

  void toggleOpen({
    required List<TranscriptLine> primaryLines,
    List<TranscriptLine> secondaryLines = const [],
  }) {
    final nextOpen = !state.isOpen;
    state = state.copyWith(isOpen: nextOpen);
    if (nextOpen && state.response == null && !state.isLoading) {
      unawaited(
        load(primaryLines: primaryLines, secondaryLines: secondaryLines),
      );
    }
  }

  void close() {
    if (!state.isOpen) return;
    state = state.copyWith(isOpen: false);
  }

  Future<void> load({
    required List<TranscriptLine> primaryLines,
    List<TranscriptLine> secondaryLines = const [],
  }) async {
    final userId = ref.read(accountSessionCtrlProvider).userId;
    if (userId == null || userId.isEmpty) {
      state = state.copyWith(
        isLoading: false,
        hasError: false,
        requiresSignIn: true,
      );
      return;
    }
    if (primaryLines.isEmpty) {
      state = state.copyWith(
        isLoading: false,
        hasError: false,
        requiresSignIn: false,
        clearResponse: true,
        batchIndex: 0,
        selectedIds: const <String>{},
      );
      return;
    }

    final gen = ++_requestGen;
    state = state.copyWith(
      isLoading: true,
      hasError: false,
      requiresSignIn: false,
    );

    final sessionLang = ref.read(playerControllerProvider)?.language;
    final prefs = ref.read(appPreferencesCtrlProvider).value;
    final language = (sessionLang != null && sessionLang.trim().isNotEmpty)
        ? sessionLang.trim()
        : (prefs?.effectiveLearningLanguage ?? 'en');
    final nativeLanguage = prefs?.effectiveNativeLanguage;
    final matcher = TranscriptSecondaryMatcher.from(secondaryLines);
    final inputs = <MediaHighlightLineInput>[
      for (var i = 0; i < primaryLines.length; i++)
        MediaHighlightLineInput(
          index: i,
          startMs: primaryLines[i].startMs,
          endMs: primaryLines[i].startMs + primaryLines[i].durationMs,
          text: primaryLines[i].text,
          translation: matcher.match(primaryLines[i])?.text,
        ),
    ];

    try {
      final response = await ref
          .read(mediaHighlightsApiProvider)
          .fetchHighlights(
            language: language,
            nativeLanguage: nativeLanguage,
            lines: inputs,
          );
      if (!ref.mounted || gen != _requestGen) return;
      state = state.copyWith(
        isLoading: false,
        hasError: false,
        requiresSignIn: false,
        response: response,
        batchIndex: 0,
        selectedIds: const <String>{},
      );
    } on Object catch (e, st) {
      _log.warning('highlights load failed for $mediaId: $e', e, st);
      if (!ref.mounted || gen != _requestGen) return;
      state = state.copyWith(isLoading: false, hasError: true);
    }
  }

  void nextBatch() {
    final count = state.batchCount;
    if (count <= 1) return;
    state = state.copyWith(batchIndex: (state.batchIndex + 1) % count);
  }

  void toggleSelection(String highlightId) {
    final next = Set<String>.from(state.selectedIds);
    if (!next.add(highlightId)) {
      next.remove(highlightId);
    }
    state = state.copyWith(selectedIds: next);
  }

  void clearSelection() {
    if (state.selectedIds.isEmpty) return;
    state = state.copyWith(selectedIds: const <String>{});
  }

  Future<HighlightClipSaveResult> saveSelectedClip() async {
    final items = state.selectedItems;
    if (items.isEmpty) {
      throw const HighlightClipExportException(
        HighlightClipExportFailureReason.invalidInput,
      );
    }
    final userId = ref.read(accountSessionCtrlProvider).userId;
    if (userId == null || userId.isEmpty) {
      throw const HighlightClipExportException(
        HighlightClipExportFailureReason.signInRequired,
      );
    }
    final sessionLang = ref.read(playerControllerProvider)?.language;
    final prefs = ref.read(appPreferencesCtrlProvider).value;
    final language = (sessionLang != null && sessionLang.trim().isNotEmpty)
        ? sessionLang.trim()
        : (prefs?.effectiveLearningLanguage ?? 'en');
    final nativeLanguage = prefs?.effectiveNativeLanguage;

    state = state.copyWith(isSavingClip: true);
    try {
      final result = await ref
          .read(highlightClipServiceProvider)
          .saveClip(
            sourceMediaId: mediaId,
            signedInUserId: userId,
            language: language,
            nativeLanguage: nativeLanguage,
            cues: [
              for (final item in items)
                HighlightClipSourceCue(
                  startMs: item.startMs,
                  endMs: item.endMs,
                  text: item.text,
                  translation: item.translation,
                ),
            ],
          );
      if (ref.mounted) {
        state = state.copyWith(
          isSavingClip: false,
          selectedIds: const <String>{},
        );
      }
      return result;
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(isSavingClip: false);
      }
      rethrow;
    }
  }
}
