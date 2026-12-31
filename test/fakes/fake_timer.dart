import 'dart:async';

/// Manually triggered one-shot [Timer] double for deterministic coordinator
/// tests.
final class FakeTimer implements Timer {
  FakeTimer(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;
  int cancelCount = 0;
  bool _active = true;
  bool fired = false;

  void fire() {
    if (!_active) return;
    _active = false;
    fired = true;
    callback();
  }

  @override
  int get tick => 0;

  @override
  void cancel() {
    cancelCount++;
    _active = false;
  }

  @override
  bool get isActive => _active;
}
