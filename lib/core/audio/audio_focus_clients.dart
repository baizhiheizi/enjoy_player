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
