/// Helpers to avoid re-entering Flutter's [MouseTracker] device-update phase.
library;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Runs [action] after the current frame so it cannot re-enter
/// `MouseTracker._deviceUpdatePhase`.
///
/// Calling [State.setState] or notifying a [ValueNotifier] from
/// [MouseRegion.onEnter] / [onExit] can rebuild annotations while the
/// tracker is still updating. On desktop that trips the debug assertion
/// `!_debugDuringDeviceUpdate` and floods logs (often when a platform view
/// such as WebView2 is parked/moved under the cursor).
void runOutsideMouseTracker(VoidCallback action) {
  final binding = WidgetsBinding.instance;
  binding.addPostFrameCallback((_) => action());
  if (binding.schedulerPhase == SchedulerPhase.idle &&
      !binding.hasScheduledFrame) {
    binding.scheduleFrame();
  }
}

/// Like [runOutsideMouseTracker], but no-ops when [mounted] is false.
void runOutsideMouseTrackerIfMounted(
  bool Function() mounted,
  VoidCallback action,
) {
  runOutsideMouseTracker(() {
    if (!mounted()) return;
    action();
  });
}

final Expando<List<Object?>> _pendingNotifierValues = Expando<List<Object?>>(
  'pendingMouseTrackerNotifierValues',
);

/// Defers assigning [notifier]'s value (last write wins within the frame).
void setValueNotifierOutsideMouseTracker<T>(
  ValueNotifier<T> notifier,
  T value,
) {
  final pending = _pendingNotifierValues[notifier];
  if (pending != null) {
    pending[0] = value;
    return;
  }
  if (notifier.value == value) return;
  final box = <Object?>[value];
  _pendingNotifierValues[notifier] = box;
  runOutsideMouseTracker(() {
    final latest = _pendingNotifierValues[notifier];
    _pendingNotifierValues[notifier] = null;
    if (latest == null) return;
    final next = latest[0] as T;
    if (notifier.value == next) return;
    notifier.value = next;
  });
}
