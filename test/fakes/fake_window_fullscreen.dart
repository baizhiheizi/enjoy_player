import 'package:enjoy_player/core/window/window_fullscreen_provider.dart';

/// Recording [WindowFullscreen] double backed by in-memory state.
class FakeWindowFullscreen extends WindowFullscreen {
  FakeWindowFullscreen({required bool fullscreen}) : _isFullscreen = fullscreen;

  bool _isFullscreen;
  final List<bool> setFullscreenCalls = <bool>[];
  int toggleCalls = 0;

  @override
  bool build() => _isFullscreen;

  @override
  Future<void> setFullscreen(bool value) async {
    _isFullscreen = value;
    state = value;
    setFullscreenCalls.add(value);
  }

  @override
  Future<void> toggle() async {
    toggleCalls++;
    await setFullscreen(!state);
  }
}
