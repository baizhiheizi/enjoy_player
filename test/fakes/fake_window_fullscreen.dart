import 'package:enjoy_player/core/window/window_fullscreen_provider.dart';

/// Recording [WindowFullscreen] double backed by in-memory state.
class FakeWindowFullscreen extends WindowFullscreen {
  FakeWindowFullscreen({required bool fullscreen}) : _isFullscreen = fullscreen;

  bool _isFullscreen;
  final List<bool> _setFullscreenCalls = <bool>[];
  int _toggleCalls = 0;

  List<bool> setFullscreenCalls() => _setFullscreenCalls;
  int toggleCalls() => _toggleCalls;

  @override
  bool build() => _isFullscreen;

  @override
  Future<void> setFullscreen(bool value) async {
    _isFullscreen = value;
    state = value;
    _setFullscreenCalls.add(value);
  }

  @override
  Future<void> toggle() async {
    _toggleCalls++;
    await setFullscreen(!state);
  }
}
