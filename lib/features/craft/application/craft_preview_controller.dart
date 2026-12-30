/// Craft card playback adapter backed by [RecordingPreviewTransport].
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart' as mk;

import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/features/craft/application/craft_card_audio_engine.dart';

class CraftPreviewController implements CraftCardAudioEngine {
  CraftPreviewController({
    RecordingPreviewTransport? player,
    bool? ownsPlayer,
    this._audioFocus,
    this._playerFactory,
    this._ensureInitialized,
  }) : _injectedPlayer = player,
       _ownsPlayer = ownsPlayer ?? (player == null);

  final RecordingPreviewTransport? _injectedPlayer;
  final bool _ownsPlayer;
  final AudioFocusCoordinator? _audioFocus;
  final mk.Player Function()? _playerFactory;
  final void Function()? _ensureInitialized;
  RecordingPreviewTransport? _player;
  StreamSubscription<void>? _completeSub;
  final _completeController = StreamController<void>.broadcast();
  bool _disposed = false;

  @override
  Stream<void> get onComplete => _completeController.stream;

  @override
  Future<bool> playFile(String path) async {
    if (_disposed) return false;
    final player = _ensurePlayer();
    return player.playFile(path);
  }

  @override
  Future<void> pause() async {
    if (_disposed) return;
    await _player?.pause();
  }

  @override
  Future<bool> resume() async {
    if (_disposed) return false;
    final player = _player;
    if (player == null) return false;
    return player.resume();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_disposed) return;
    await _player?.seek(position);
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;
    await _player?.stop();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _completeSub?.cancel();
    _completeSub = null;
    final player = _player;
    _player = null;
    try {
      if (_ownsPlayer && player != null) {
        await player.dispose();
      }
    } finally {
      if (!_completeController.isClosed) {
        await _completeController.close();
      }
    }
  }

  RecordingPreviewTransport _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final created =
        _injectedPlayer ??
        RecordingPreviewPlayer(
          audioFocus: _audioFocus,
          resolveAudioFocus: _audioFocus == null
              ? AudioFocusCoordinator.ensureProcessActive
              : null,
          playerFactory: _playerFactory,
          ensureInitialized: _ensureInitialized,
        );
    _player = created;
    _completeSub = created.completed.listen((_) {
      if (_disposed) return;
      if (!_completeController.isClosed) _completeController.add(null);
    });
    return created;
  }
}

final craftCardAudioEngineFactoryProvider =
    Provider<CraftCardAudioEngine Function()>(
      (ref) => CraftPreviewController.new,
    );
