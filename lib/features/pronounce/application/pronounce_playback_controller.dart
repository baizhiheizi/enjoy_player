/// App-wide single pronounce playback session.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_audio_engine.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_service.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_target.dart';

part 'pronounce_playback_controller.g.dart';

const _kUrlCacheMax = 32;

final pronounceAudioEngineFactoryProvider =
    Provider<PronounceAudioEngine Function()>(
      (ref) =>
          () => MediaKitPronounceEngine(
            audioFocus: ref.read(audioFocusCoordinatorProvider),
          ),
    );

@Riverpod(keepAlive: true)
class PronouncePlaybackController extends _$PronouncePlaybackController {
  static final _log = logNamed('Pronounce');

  PronounceAudioEngine? _engine;
  StreamSubscription<void>? _completeSub;
  final SingleFlightGate _gate = SingleFlightGate();
  final L1Store<String, String> _urlCache = L1Store(capacity: _kUrlCacheMax);

  @override
  PronouncePlaybackState build() {
    ref.onDispose(() {
      unawaited(_tearDown());
    });
    return const PronouncePlaybackState.idle();
  }

  PronounceAudioEngine _ensureEngine() {
    final existing = _engine;
    if (existing != null) return existing;
    final created = ref.read(pronounceAudioEngineFactoryProvider)();
    _engine = created;
    _completeSub = created.onComplete.listen((_) {
      if (!ref.mounted) return;
      if (state.isPlaying) {
        state = const PronouncePlaybackState.idle();
      }
    });
    return created;
  }

  /// Plays [url], recreating the engine once if the existing instance is stale
  /// (common after hot reload of the keepAlive controller).
  Future<bool> _playUrl(String url, int gen) async {
    final engine = _ensureEngine();
    try {
      return await engine.playUrl(url);
    } on Object {
      if (_gate.isStale(gen) || !ref.mounted) return false;
      await _resetEngine();
      if (_gate.isStale(gen) || !ref.mounted) return false;
      return _ensureEngine().playUrl(url);
    }
  }

  Future<void> _resetEngine() async {
    await _completeSub?.cancel();
    _completeSub = null;
    await _engine?.dispose();
    _engine = null;
  }

  Future<void> _tearDown() async {
    _gate.bump();
    await _resetEngine();
    _urlCache.clear();
  }

  void _putCache(String key, String url) {
    _urlCache.put(key, url);
  }

  /// Tap-to-play / tap-to-stop for [target].
  Future<void> play(PronounceTarget target) async {
    if (state.isPlayingFor(target) || state.isLoadingFor(target)) {
      await stop();
      return;
    }

    final gen = _gate.bump();
    await _engine?.stop();
    if (_gate.isStale(gen) || !ref.mounted) return;

    state = PronouncePlaybackState(
      phase: PronouncePlaybackPhase.loading,
      target: target,
    );

    try {
      var url = _urlCache.peek(target.cacheKey);
      if (url == null) {
        final result = await ref
            .read(pronounceServiceProvider)
            .pronounce(text: target.text, locale: target.resolvedLocale);
        if (_gate.isStale(gen) || !ref.mounted) return;
        url = result.audioUrl;
        if (url.isEmpty) {
          throw const NetworkFailure('Empty pronunciation audio URL');
        }
        _putCache(target.cacheKey, url);
      }

      if (_gate.isStale(gen) || !ref.mounted) return;

      final started = await _playUrl(url, gen);
      if (_gate.isStale(gen) || !ref.mounted) {
        await _engine?.stop();
        return;
      }
      if (!started) {
        state = const PronouncePlaybackState.idle();
        return;
      }
      state = PronouncePlaybackState(
        phase: PronouncePlaybackPhase.playing,
        target: target,
      );
    } on AppFailure catch (e) {
      if (_gate.isStale(gen) || !ref.mounted) return;
      _log.info('pronounce failed: $e');
      state = PronouncePlaybackState(
        phase: PronouncePlaybackPhase.error,
        target: target,
        errorMessage: e.message,
      );
      rethrow;
    } on Object catch (e, st) {
      if (_gate.isStale(gen) || !ref.mounted) return;
      _log.warning('pronounce unexpected error', e, st);
      state = PronouncePlaybackState(
        phase: PronouncePlaybackPhase.error,
        target: target,
        errorMessage: e.toString(),
      );
      Error.throwWithStackTrace(NetworkFailure(e.toString()), st);
    }
  }

  Future<void> stop() async {
    final gen = _gate.bump();
    await _engine?.stop();
    if (_gate.isStale(gen) || !ref.mounted) return;
    state = const PronouncePlaybackState.idle();
  }
}
