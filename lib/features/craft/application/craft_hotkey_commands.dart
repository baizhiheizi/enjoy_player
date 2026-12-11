/// Craft workbench hotkey commands (issue #1644).
///
/// The Craft 2.0 spec promised player-style keys on the card feed: Space
/// toggles the focused card's audio, R records/stops a Mini-Echo take, G
/// replays the latest take, V opens its assessment. Commands are gated on
/// the `/craft` route and on a resolvable focused entry, and register ahead
/// of the shadow-reading/player commands so they win on the workbench even
/// when a player session exists elsewhere.
library;

import 'dart:async';

import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/presentation/craft_mini_echo_assessment.dart';
import 'package:enjoy_player/features/hotkeys/application/escape_dismissal.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkey_command.dart';

bool craftHotkeyPathApplies(String path) => path == '/craft';

bool _overlayOpen(HotkeyCtx ctx) =>
    navigatorHasTopPopupRoute(ctx.shellNavigatorState) ||
    navigatorHasTopPopupRoute(ctx.rootNavigatorState);

({CraftEntriesState state, CraftEntriesController controller})? _craftCtx(
  HotkeyCtx ctx,
) {
  if (!craftHotkeyPathApplies(ctx.path)) return null;
  if (_overlayOpen(ctx)) return null;
  final state = ctx.read(craftEntriesControllerProvider);
  if (state.effectiveFocusedEntryId == null) return null;
  return (
    state: state,
    controller: ctx.read(craftEntriesControllerProvider.notifier),
  );
}

class CraftTogglePlayCommand extends HotkeyCommand {
  const CraftTogglePlayCommand();

  @override
  String get actionId => 'craft.togglePlay';

  @override
  bool canExecute(HotkeyCtx ctx) {
    final c = _craftCtx(ctx);
    if (c == null) return false;
    final s = c.state;
    return !s.isCapturing &&
        !s.isStartingCapture &&
        s.recordingEchoEntryId == null &&
        s.startingEchoEntryId == null &&
        s.streamingEntry == null;
  }

  @override
  void execute(HotkeyCtx ctx) {
    unawaited(
      ctx.read(craftEntriesControllerProvider.notifier).toggleFocusedPlay(),
    );
  }
}

class CraftToggleRecordingCommand extends HotkeyCommand {
  const CraftToggleRecordingCommand();

  @override
  String get actionId => 'craft.toggleRecording';

  @override
  bool canExecute(HotkeyCtx ctx) {
    final c = _craftCtx(ctx);
    if (c == null) return false;
    final s = c.state;
    if (s.isCapturing ||
        s.isStartingCapture ||
        s.assessingEchoEntryId != null) {
      return false;
    }
    final startingId = s.startingEchoEntryId;
    if (startingId != null) {
      return startingId == s.effectiveFocusedEntryId;
    }
    final recordingId = s.recordingEchoEntryId;
    return recordingId == null || recordingId == s.effectiveFocusedEntryId;
  }

  @override
  void execute(HotkeyCtx ctx) {
    unawaited(
      ctx.read(craftEntriesControllerProvider.notifier).toggleFocusedMiniEcho(),
    );
  }
}

class CraftPlayRecordingCommand extends HotkeyCommand {
  const CraftPlayRecordingCommand();

  @override
  String get actionId => 'craft.playRecording';

  @override
  bool canExecute(HotkeyCtx ctx) {
    final c = _craftCtx(ctx);
    if (c == null) return false;
    if (c.state.isCapturing ||
        c.state.isStartingCapture ||
        c.state.recordingEchoEntryId != null ||
        c.state.startingEchoEntryId != null) {
      return false;
    }
    return c.controller.hasTakeFor(c.state.effectiveFocusedEntryId!);
  }

  @override
  void execute(HotkeyCtx ctx) {
    unawaited(
      ctx
          .read(craftEntriesControllerProvider.notifier)
          .toggleFocusedTakePlayback(),
    );
  }
}

class CraftToggleAssessmentCommand extends HotkeyCommand {
  const CraftToggleAssessmentCommand();

  @override
  String get actionId => 'craft.toggleAssessment';

  @override
  bool canExecute(HotkeyCtx ctx) {
    final c = _craftCtx(ctx);
    if (c == null) return false;
    final s = c.state;
    if (s.isCapturing ||
        s.isStartingCapture ||
        s.recordingEchoEntryId != null ||
        s.startingEchoEntryId != null ||
        s.assessingEchoEntryId != null) {
      return false;
    }
    return c.controller.hasViewableAssessmentFor(s.effectiveFocusedEntryId!);
  }

  @override
  void execute(HotkeyCtx ctx) {
    unawaited(_show(ctx));
  }

  Future<void> _show(HotkeyCtx ctx) async {
    final navContext = ctx.routerNavigatorContext;
    if (navContext == null) return;
    final controller = ctx.read(craftEntriesControllerProvider.notifier);
    final entryId = ctx
        .read(craftEntriesControllerProvider)
        .effectiveFocusedEntryId;
    if (entryId == null) return;
    final entry = await controller.resolveEntry(entryId);
    if (entry == null || !navContext.mounted) return;
    await showCraftMiniEchoAssessment(
      context: navContext,
      read: ctx.read,
      entry: entry,
    );
  }
}

final List<HotkeyCommand> craftHotkeyCommands = [
  const CraftTogglePlayCommand(),
  const CraftToggleRecordingCommand(),
  const CraftPlayRecordingCommand(),
  const CraftToggleAssessmentCommand(),
];
