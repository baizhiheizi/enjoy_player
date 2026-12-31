/// State and orchestration for in-place v2 transcript highlight groups.
library;

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/list_equality.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/player/application/ruler_geometry.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_alignment.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

export 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart'
    show MediaHighlightSegment, groundMediaHighlightSegments;

final _log = logNamed('transcript.highlights');

enum HighlightToggleOutcome {
  enabled,
  disabled,
  loading,
  signInRequired,
  empty,
  failed,
}

int snapHighlightSegmentIndex({
  required List<MediaHighlightSegment> segments,
  required int cueIndex,
}) {
  if (segments.isEmpty) return -1;
  for (var i = 0; i < segments.length; i++) {
    if (segments[i].containsCue(cueIndex)) return i;
  }
  for (var i = 0; i < segments.length; i++) {
    if (segments[i].startCueIndex > cueIndex) return i;
  }
  return segments.length - 1;
}

int snapHighlightSegmentIndexForTime({
  required List<MediaHighlightSegment> segments,
  required double seconds,
}) {
  if (segments.isEmpty) return -1;
  final ms = (seconds * 1000).round();
  for (var i = 0; i < segments.length; i++) {
    if (segments[i].containsMs(ms)) return i;
  }
  for (var i = 0; i < segments.length; i++) {
    if (segments[i].startMs > ms) return i;
  }
  return segments.length - 1;
}

@immutable
final class MediaHighlightsState {
  const MediaHighlightsState({
    this.filterEnabled = false,
    this.isLoading = false,
    this.hasError = false,
    this.requiresSignIn = false,
    this.response,
    this.segments = const <MediaHighlightSegment>[],
    this.activeGroupIndex = 0,
    this.noteExpanded = false,
  });

  final bool filterEnabled;
  final bool isLoading;
  final bool hasError;
  final bool requiresSignIn;
  final MediaHighlightsResponse? response;
  final List<MediaHighlightSegment> segments;
  final int activeGroupIndex;
  final bool noteExpanded;

  bool get hasSegments => segments.isNotEmpty;

  bool get isFilterActive => filterEnabled && segments.isNotEmpty;

  MediaHighlightSegment? get activeSegment {
    if (activeGroupIndex < 0 || activeGroupIndex >= segments.length) {
      return null;
    }
    return segments[activeGroupIndex];
  }

  bool get atFirstGroup => activeGroupIndex <= 0;

  bool get atLastGroup =>
      segments.isEmpty || activeGroupIndex >= segments.length - 1;

  int segmentIndexForCue(int cueIndex) {
    for (var i = 0; i < segments.length; i++) {
      if (segments[i].containsCue(cueIndex)) return i;
    }
    return -1;
  }

  List<RulerHighlightSpan> rulerSpans(double durationSec) {
    if (durationSec <= 0 || segments.isEmpty) return const [];
    return [
      for (final seg in segments)
        (
          start: (seg.startSeconds / durationSec).clamp(0.0, 1.0),
          end: (seg.endSeconds / durationSec).clamp(0.0, 1.0),
        ),
    ];
  }

  MediaHighlightsState copyWith({
    bool? filterEnabled,
    bool? isLoading,
    bool? hasError,
    bool? requiresSignIn,
    MediaHighlightsResponse? response,
    bool clearResponse = false,
    List<MediaHighlightSegment>? segments,
    int? activeGroupIndex,
    bool? noteExpanded,
  }) => MediaHighlightsState(
    filterEnabled: filterEnabled ?? this.filterEnabled,
    isLoading: isLoading ?? this.isLoading,
    hasError: hasError ?? this.hasError,
    requiresSignIn: requiresSignIn ?? this.requiresSignIn,
    response: clearResponse ? null : (response ?? this.response),
    segments: segments ?? this.segments,
    activeGroupIndex: activeGroupIndex ?? this.activeGroupIndex,
    noteExpanded: noteExpanded ?? this.noteExpanded,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaHighlightsState &&
          other.filterEnabled == filterEnabled &&
          other.isLoading == isLoading &&
          other.hasError == hasError &&
          other.requiresSignIn == requiresSignIn &&
          other.response == response &&
          listEquals(other.segments, segments) &&
          other.activeGroupIndex == activeGroupIndex &&
          other.noteExpanded == noteExpanded;

  @override
  int get hashCode => Object.hash(
    filterEnabled,
    isLoading,
    hasError,
    requiresSignIn,
    response,
    Object.hashAll(segments),
    activeGroupIndex,
    noteExpanded,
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

  Future<HighlightToggleOutcome> load({
    required List<TranscriptLine> primaryLines,
    List<TranscriptLine> secondaryLines = const [],
    String? language,
  }) async {
    final userId = ref.read(accountSessionCtrlProvider).userId;
    if (userId == null || userId.isEmpty) {
      state = state.copyWith(
        isLoading: false,
        hasError: false,
        requiresSignIn: true,
        filterEnabled: false,
      );
      return HighlightToggleOutcome.signInRequired;
    }
    if (primaryLines.isEmpty) {
      state = state.copyWith(
        isLoading: false,
        hasError: false,
        requiresSignIn: false,
        filterEnabled: false,
        clearResponse: true,
        segments: const <MediaHighlightSegment>[],
        activeGroupIndex: 0,
        noteExpanded: false,
      );
      return HighlightToggleOutcome.empty;
    }

    final gen = ++_requestGen;
    state = state.copyWith(
      isLoading: true,
      hasError: false,
      requiresSignIn: false,
    );

    final prefs = ref.read(appPreferencesCtrlProvider).value;
    final resolvedLanguage = (language != null && language.trim().isNotEmpty)
        ? language.trim()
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
            language: resolvedLanguage,
            nativeLanguage: nativeLanguage,
            lines: inputs,
          );
      if (!ref.mounted || gen != _requestGen) {
        return HighlightToggleOutcome.loading;
      }
      final grounded = groundMediaHighlightSegments(
        response.segments,
        primaryLines.length,
      );
      state = state.copyWith(
        isLoading: false,
        hasError: false,
        requiresSignIn: false,
        response: response,
        segments: grounded,
        activeGroupIndex: 0,
        noteExpanded: false,
      );
      return grounded.isEmpty
          ? HighlightToggleOutcome.empty
          : HighlightToggleOutcome.enabled;
    } on Object catch (e, st) {
      _log.warning('highlights load failed for $mediaId: $e', e, st);
      if (!ref.mounted || gen != _requestGen) {
        return HighlightToggleOutcome.loading;
      }
      state = state.copyWith(
        isLoading: false,
        hasError: true,
        filterEnabled: false,
      );
      return HighlightToggleOutcome.failed;
    }
  }

  MediaHighlightSegment? enableFilterAtCue(
    int cueIndex, {
    required int lineCount,
  }) {
    final grounded = groundMediaHighlightSegments(state.segments, lineCount);
    if (grounded.isEmpty) {
      state = state.copyWith(
        filterEnabled: false,
        segments: grounded,
        activeGroupIndex: 0,
        noteExpanded: false,
      );
      return null;
    }
    final snapped = snapHighlightSegmentIndex(
      segments: grounded,
      cueIndex: cueIndex,
    );
    state = state.copyWith(
      filterEnabled: true,
      segments: grounded,
      activeGroupIndex: snapped,
      noteExpanded: false,
    );
    return grounded[snapped];
  }

  MediaHighlightSegment? disableFilter() {
    final active = state.activeSegment;
    if (!state.filterEnabled && !state.noteExpanded) return active;
    state = state.copyWith(filterEnabled: false, noteExpanded: false);
    return active;
  }

  void regroundForLineCount(int lineCount) {
    final grounded = groundMediaHighlightSegments(state.segments, lineCount);
    if (listEquals(grounded, state.segments)) return;
    final clampedIndex = grounded.isEmpty
        ? 0
        : state.activeGroupIndex.clamp(0, grounded.length - 1);
    final changedGroup = clampedIndex != state.activeGroupIndex;
    state = state.copyWith(
      segments: grounded,
      filterEnabled: state.filterEnabled && grounded.isNotEmpty,
      activeGroupIndex: clampedIndex,
      noteExpanded: !changedGroup && state.noteExpanded,
    );
  }

  void selectGroup(int index) {
    if (state.segments.isEmpty) return;
    final clamped = index.clamp(0, state.segments.length - 1);
    if (clamped == state.activeGroupIndex) return;
    state = state.copyWith(activeGroupIndex: clamped, noteExpanded: false);
  }

  void syncGroupForCue(int cueIndex) {
    if (!state.isFilterActive) return;
    final idx = state.segmentIndexForCue(cueIndex);
    if (idx < 0 || idx == state.activeGroupIndex) return;
    state = state.copyWith(activeGroupIndex: idx, noteExpanded: false);
  }

  void syncGroupForTime(double seconds) {
    if (!state.isFilterActive) return;
    final idx = snapHighlightSegmentIndexForTime(
      segments: state.segments,
      seconds: seconds,
    );
    if (idx < 0 || idx == state.activeGroupIndex) return;
    state = state.copyWith(activeGroupIndex: idx, noteExpanded: false);
  }

  void toggleNoteExpanded() {
    final seg = state.activeSegment;
    if (seg == null || !seg.hasInfo) return;
    state = state.copyWith(noteExpanded: !state.noteExpanded);
  }

  void setNoteExpanded(bool value) {
    if (state.noteExpanded == value) return;
    if (value && state.activeSegment?.hasInfo != true) return;
    state = state.copyWith(noteExpanded: value);
  }
}
