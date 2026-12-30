/// Client callback registry helpers for `AudioFocusCoordinator`.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';

final _log = logNamed('audioFocus');

/// Registered pause/resume callbacks for a lesson or preview audio client.
final class AudioFocusClientCallbacks {
  const AudioFocusClientCallbacks({
    required this.pause,
    this.resume,
    this.isPlaying,
  });

  final FutureOr<void> Function() pause;
  final FutureOr<void> Function()? resume;
  final bool Function()? isPlaying;
}

/// Snapshot of the active playback owner taken prior to a handoff.
final class ActivePlaybackSnapshot {
  const ActivePlaybackSnapshot({
    this.lesson,
    this.lessonGen = 0,
    this.preview,
    this.previewGen = 0,
  });

  final Object? lesson;
  final int lessonGen;
  final Object? preview;
  final int previewGen;

  Object? get token => lesson ?? preview;
}

/// Tracks active lesson/preview/capture owners and generation-scoped grants.
final class AudioFocusOwnerState {
  final Set<Object> captureTokens = <Object>{};
  final Map<Object, int> captureTokenGens = <Object, int>{};

  Object? activeLesson;
  Object? activePreview;
  Object? handoffPrevOwner;
  int activeLessonGen = 0;
  int activePreviewGen = 0;
  int focusGen = 0;
  int interruptionGen = 0;
  bool interrupted = false;

  bool get isCapturing => captureTokens.isNotEmpty;

  bool get hasAnyOwner =>
      activeLesson != null || activePreview != null || captureTokens.isNotEmpty;

  bool isPlaybackActive(Object token, {required bool disposed}) =>
      !disposed &&
      !isCapturing &&
      !interrupted &&
      (identical(activeLesson, token) || identical(activePreview, token));

  bool ownsPlaybackGrant(
    Object token, {
    required bool isLesson,
    required int gen,
    required bool disposed,
  }) =>
      !disposed &&
      !isCapturing &&
      !interrupted &&
      gen == focusGen &&
      (isLesson
          ? identical(activeLesson, token) && activeLessonGen == gen
          : identical(activePreview, token) && activePreviewGen == gen);

  bool ownsCaptureGrant(
    Object token,
    int gen,
    int expectedInterruptionGen, {
    required bool disposed,
  }) =>
      !disposed &&
      !interrupted &&
      interruptionGen == expectedInterruptionGen &&
      captureTokens.contains(token) &&
      captureTokenGens[token] == gen;

  ActivePlaybackSnapshot snapshotPlayback() => ActivePlaybackSnapshot(
    lesson: activeLesson,
    lessonGen: activeLessonGen,
    preview: activePreview,
    previewGen: activePreviewGen,
  );

  void claimPlayback(Object token, {required bool isLesson, required int gen}) {
    activeLesson = isLesson ? token : null;
    activeLessonGen = isLesson ? gen : 0;
    activePreview = isLesson ? null : token;
    activePreviewGen = isLesson ? 0 : gen;
  }

  void restorePlayback(ActivePlaybackSnapshot prev) {
    activeLesson = prev.lesson;
    activeLessonGen = prev.lessonGen;
    activePreview = prev.preview;
    activePreviewGen = prev.previewGen;
  }

  void releaseOwnerIfMatch(
    Object token, {
    required bool isLesson,
    required int gen,
  }) {
    if (isLesson && identical(activeLesson, token) && activeLessonGen == gen) {
      activeLesson = null;
      activeLessonGen = 0;
    } else if (!isLesson &&
        identical(activePreview, token) &&
        activePreviewGen == gen) {
      activePreview = null;
      activePreviewGen = 0;
    }
  }

  void releaseCaptureIfMatch(Object token, int gen) {
    if (captureTokenGens[token] == gen) {
      captureTokens.remove(token);
      captureTokenGens.remove(token);
    }
  }

  void clearPlaybackOwners() {
    activeLesson = null;
    activeLessonGen = 0;
    activePreview = null;
    activePreviewGen = 0;
  }

  bool clearToken(Object token, {bool? isLesson}) {
    var cleared = false;
    if (identical(handoffPrevOwner, token)) handoffPrevOwner = null;
    if (isLesson != false && identical(activeLesson, token)) {
      activeLesson = null;
      activeLessonGen = 0;
      cleared = true;
    }
    if (isLesson != true && identical(activePreview, token)) {
      activePreview = null;
      activePreviewGen = 0;
      cleared = true;
    }
    if (cleared) focusGen++;
    return cleared;
  }

  void resetAll() {
    captureTokens.clear();
    captureTokenGens.clear();
    clearPlaybackOwners();
    handoffPrevOwner = null;
    interrupted = false;
  }
}

/// Manages registered lesson/preview callbacks and safe pause/resume dispatch.
final class AudioFocusClientRegistry {
  static final Map<Object, AudioFocusClientCallbacks> processLessons =
      <Object, AudioFocusClientCallbacks>{};

  final Map<Object, AudioFocusClientCallbacks> lessons =
      <Object, AudioFocusClientCallbacks>{};
  final Map<Object, AudioFocusClientCallbacks> previews =
      <Object, AudioFocusClientCallbacks>{};
  final Set<Object> interruptedLessons = <Object>{};
  final Set<Object> interruptedPreviews = <Object>{};

  Map<Object, AudioFocusClientCallbacks> effectiveLessons({
    required bool useProcessLessons,
  }) => useProcessLessons ? {...processLessons, ...lessons} : lessons;

  bool hasActiveOwner(
    ActivePlaybackSnapshot snapshot, {
    required bool useProcessLessons,
  }) {
    if (snapshot.lesson != null) {
      return effectiveLessons(
        useProcessLessons: useProcessLessons,
      ).containsKey(snapshot.lesson);
    }
    if (snapshot.preview != null) {
      return previews.containsKey(snapshot.preview);
    }
    return false;
  }

  void recordInterrupted({
    required bool useProcessLessons,
    required Object? activeLesson,
    required Object? activePreview,
  }) {
    interruptedLessons.clear();
    interruptedPreviews.clear();
    for (final entry in effectiveLessons(
      useProcessLessons: useProcessLessons,
    ).entries) {
      final playing = entry.value.isPlaying?.call() ?? false;
      if (playing || identical(activeLesson, entry.key)) {
        interruptedLessons.add(entry.key);
      }
    }
    for (final entry in previews.entries) {
      final playing = entry.value.isPlaying?.call() ?? false;
      if (playing || identical(activePreview, entry.key)) {
        interruptedPreviews.add(entry.key);
      }
    }
  }

  Future<bool> pauseLessons({
    required bool useProcessLessons,
    Object? except,
  }) async {
    final entries = List<MapEntry<Object, AudioFocusClientCallbacks>>.of(
      effectiveLessons(useProcessLessons: useProcessLessons).entries,
    );
    final results = await Future.wait([
      for (final entry in entries)
        if (!identical(entry.key, except))
          _invokeSafe(entry.value.pause, 'pause lesson'),
    ]);
    return results.every((ok) => ok);
  }

  Future<bool> pausePreviews({Object? except}) async {
    final entries = List<MapEntry<Object, AudioFocusClientCallbacks>>.of(
      previews.entries,
    );
    final results = await Future.wait([
      for (final entry in entries)
        if (!identical(entry.key, except))
          _invokeSafe(entry.value.pause, 'pause preview'),
    ]);
    return results.every((ok) => ok);
  }

  Future<void> resumeClients({
    required List<Object> lessonsToResume,
    required List<Object> previewsToResume,
    required bool useProcessLessons,
  }) async {
    final resolvedLessons = effectiveLessons(
      useProcessLessons: useProcessLessons,
    );
    for (final token in lessonsToResume) {
      await _invokeSafe(resolvedLessons[token]?.resume, 'resume lesson');
    }
    for (final token in previewsToResume) {
      await _invokeSafe(previews[token]?.resume, 'resume preview');
    }
  }

  void clearInterrupted() {
    interruptedLessons.clear();
    interruptedPreviews.clear();
  }

  void clearAll() {
    lessons.clear();
    previews.clear();
    clearInterrupted();
  }

  Future<bool> _invokeSafe(
    FutureOr<void> Function()? action,
    String label,
  ) async {
    if (action == null) return true;
    try {
      await action();
      return true;
    } on Object catch (e, st) {
      _log.warning('audio focus $label failed', e, st);
      return false;
    }
  }
}
