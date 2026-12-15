/// State and dependency seam between [CraftMiniEchoCoordinator] and the
/// owning controller.
library;

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_session.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

/// The state + dependency seam between [CraftMiniEchoCoordinator] and the
/// owning controller: closures the controller binds to its own live state
/// and provider reads — never a raw `Ref`.
final class CraftMiniEchoScope {
  CraftMiniEchoScope({
    required this.isMounted,
    required this.readCurrentUserId,
    required this.readState,
    required this.updateState,
    required this.syncCaptureActive,
    required this.newCaptureChannel,
    required this.stopPlayback,
    required this.stopTakePreview,
    required this.retainTake,
    required this.readAssessmentService,
    required this.readDatabase,
    required this.enqueueSync,
    required this.focusEntry,
    required this.readKnownEntry,
    required this.updateKnownEntry,
    required this.isStoppingVoice,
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

  /// Republishes the global capture-active flag from live state; publishes
  /// false while unmounted.
  final void Function() syncCaptureActive;

  /// Creates a fresh capture channel bound to the user's input device.
  final CraftCaptureSession Function() newCaptureChannel;

  final Future<void> Function() stopPlayback;

  final Future<void> Function() stopTakePreview;

  /// Retains the recorded temp take for [entryId] under [userId].
  final Future<String?> Function(
    String entryId,
    String tempPath, {
    required String userId,
  })
  retainTake;

  final AssessmentService Function() readAssessmentService;

  final AppDatabase Function() readDatabase;

  final Future<void> Function(SyncEntityType type, String id, SyncAction action)
  enqueueSync;

  final void Function(String entryId) focusEntry;

  final CraftEntryModel? Function(String entryId) readKnownEntry;

  final void Function(CraftEntryModel entry) updateKnownEntry;

  /// Whether a voice stop is currently in flight.
  final bool Function() isStoppingVoice;
}
