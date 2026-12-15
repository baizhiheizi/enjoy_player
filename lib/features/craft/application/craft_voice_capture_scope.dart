/// State and dependency seam between [CraftVoiceCaptureCoordinator] and the
/// owning controller.
library;

import 'dart:async';

import 'package:enjoy_player/features/craft/application/craft_capture_session.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';

/// Maximum Craft voice capture duration so 16 kHz mono WAV stays under 2 MiB.
const Duration kCraftMaxVoiceDuration = Duration(seconds: 60);

/// The state + dependency seam between [CraftVoiceCaptureCoordinator] and
/// the owning controller: closures the controller binds to its own live
/// state and provider reads — never a raw `Ref`.
final class CraftVoiceCaptureScope {
  CraftVoiceCaptureScope({
    required this.isMounted,
    required this.readCurrentUserId,
    required this.readState,
    required this.updateState,
    required this.publishCaptureAmplitude,
    required this.syncCaptureActive,
    required this.newCaptureChannel,
    required this.readTimerFactory,
    required this.stopPlayback,
    required this.stopTakePreview,
    required this.submitVoiceStream,
    required this.isStoppingEcho,
  });

  /// Whether the controller is still mounted; the coordinator skips
  /// non-state side effects when it is not.
  final bool Function() isMounted;

  final String? Function() readCurrentUserId;

  final CraftEntriesState Function() readState;

  /// Applies [patch] to the live state; mounted-gating is controller policy.
  final void Function(
    CraftEntriesState Function(CraftEntriesState current) patch,
  )
  updateState;

  /// Forwards one mic amplitude tick (dBFS) to the meter listenable without
  /// touching [CraftEntriesState], so 10 Hz ticks never rebuild the feed.
  final void Function(double amplitudeDb) publishCaptureAmplitude;

  /// Republishes the global capture-active flag from live state; publishes
  /// false while unmounted.
  final void Function() syncCaptureActive;

  /// Creates a fresh capture channel bound to the user's input device.
  final CraftCaptureSession Function() newCaptureChannel;

  /// The current maximum-duration timer factory (controller-owned seam).
  final Timer Function(Duration, void Function()) Function() readTimerFactory;

  final Future<void> Function() stopPlayback;

  final Future<void> Function() stopTakePreview;

  /// Streams the finished voice clip at [audioPath] for [originatingUserId].
  final Future<void> Function(String audioPath, String originatingUserId)
  submitVoiceStream;

  /// Whether a Mini-Echo stop is currently in flight.
  final bool Function() isStoppingEcho;
}
