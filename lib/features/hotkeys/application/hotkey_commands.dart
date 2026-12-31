/// Ordered hotkey command registry + dispatch (issue #719).
///
/// Registration order IS dispatch priority — it preserves the total order of
/// the listener if-chain this replaces (modal.close → global nav → library
/// `/` → shadow-reading bus pulses → session-gated player keys), so two
/// rebound bindings can never flip behavior nondeterministically: the first
/// command (in this list's order) whose [HotkeyCommand.actionId] resolves to
/// the pressed binding and whose gate passes wins.
library;

import 'package:enjoy_player/features/craft/application/craft_hotkey_commands.dart';
import 'package:enjoy_player/features/hotkeys/application/global_hotkey_commands.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkey_command.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:enjoy_player/features/hotkeys/application/modal_close_hotkey_command.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_chord.dart';
import 'package:enjoy_player/features/library/application/library_search_hotkey_command.dart';
import 'package:enjoy_player/features/player/application/hotkeys/player_hotkey_commands.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_reading_hotkey_commands.dart';
import 'package:flutter/services.dart';

/// All registered commands, in dispatch (priority) order.
final List<HotkeyCommand> hotkeyCommands = [
  const ModalCloseHotkeyCommand(),
  ...globalHotkeyCommands,
  ...craftHotkeyCommands,
  const LibrarySearchHotkeyCommand(),
  ...shadowReadingHotkeyCommands,
  ...playerHotkeyCommands,
];

typedef _CompiledBinding = ({HotkeyCommand command, ParsedHotkey parsed});

final Expando<
  ({
    int revision,
    List<HotkeyCommand> commands,
    Map<LogicalKeyboardKey, List<_CompiledBinding>> byKey,
  })
>
_dispatchIndexCache = Expando('hotkeyDispatchIndex');

Map<LogicalKeyboardKey, List<_CompiledBinding>> _resolveDispatchIndex({
  required HotkeysCtrl ctrl,
  required List<HotkeyCommand> commands,
}) {
  final rev = ctrl.bindingsRevision();
  final cached = _dispatchIndexCache[ctrl];
  if (cached != null &&
      cached.revision == rev &&
      identical(cached.commands, commands)) {
    return cached.byKey;
  }
  final byKey = <LogicalKeyboardKey, List<_CompiledBinding>>{};
  for (final command in commands) {
    final binding = ctrl.effectiveKeys(command.actionId);
    if (binding.isEmpty) continue;
    final ParsedHotkey parsed;
    try {
      parsed = parseHotkeyString(binding);
    } on FormatException {
      continue;
    }
    final targetKey = parsed.targetKey;
    if (targetKey == null) continue;
    (byKey[targetKey] ??= []).add((command: command, parsed: parsed));
  }
  _dispatchIndexCache[ctrl] = (revision: rev, commands: commands, byKey: byKey);
  return byKey;
}

/// Resolve [event] against [ctrl]'s effective bindings and run the first
/// command (in [commands] order, defaulting to [hotkeyCommands]) whose action
/// matches and passes its gate.
///
/// Returns whether the event was handled. A matched binding whose
/// `canExecute` gate fails does not stop the scan — later commands may still
/// claim the chord (the fall-through semantics of the old if-chain).
bool dispatchHotkey({
  required KeyEvent event,
  required HotkeysCtrl ctrl,
  required HotkeyCtx ctx,
  List<HotkeyCommand>? commands,
}) {
  if (event is! KeyDownEvent) return false;
  final byKey = _resolveDispatchIndex(
    ctrl: ctrl,
    commands: commands ?? hotkeyCommands,
  );
  final snapshot = HotkeyEventSnapshot.fromEvent(event);
  final candidates = byKey[snapshot.baseKey];
  if (candidates == null) return false;
  for (final entry in candidates) {
    if (!hotkeyMatchesParsedSnapshot(snapshot, entry.parsed)) continue;
    if (!entry.command.canExecute(ctx)) continue;
    entry.command.execute(ctx);
    return true;
  }
  return false;
}
