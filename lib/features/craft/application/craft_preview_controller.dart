import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';

class CraftPreviewController implements CraftCardAudioEngine {
  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;
  final _completeController = StreamController<void>.broadcast();
  bool _disposed = false;

  @override
  Stream<void> get onComplete => _completeController.stream;

  @override
  Future<void> playFile(String path) async {
    if (_disposed) return;
    final player = _player ??= _createPlayer();
    await player.stop();
    await player.play(DeviceFileSource(path));
  }

  @override
  Future<void> playBytes(Uint8List bytes) async {
    if (_disposed) return;
    final player = _player ??= _createPlayer();
    await player.stop();
    await player.play(BytesSource(bytes));
  }

  @override
  Future<void> pause() async {
    if (_disposed) return;
    await _player?.pause();
  }

  @override
  Future<void> resume() async {
    if (_disposed) return;
    await _player?.resume();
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
  void dispose() {
    _disposed = true;
    _cancelSubscriptions();
    final player = _player;
    _player = null;
    if (player != null) unawaited(player.dispose());
    if (!_completeController.isClosed) {
      unawaited(_completeController.close());
    }
  }

  AudioPlayer _createPlayer() {
    final player = AudioPlayer();
    _completeSub = player.onPlayerComplete.listen((_) {
      if (_disposed) return;
      if (!_completeController.isClosed) _completeController.add(null);
    });
    return player;
  }

  void _cancelSubscriptions() {
    unawaited(_completeSub?.cancel());
    _completeSub = null;
  }
}
