/// Builds tooltip strings with the active keyboard shortcut (customizable via [HotkeysCtrl]).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';

import '../application/hotkeys_ctrl.dart';
import '../domain/hotkey_definitions.dart';
import 'hotkey_format.dart';

/// [baseLabel] plus formatted shortcut, e.g. `Previous line (A)`.
String hotkeyTooltipLabel(WidgetRef ref, String actionId, String baseLabel) {
  if (!isDesktop) return baseLabel;
  final custom = ref.watch(
    hotkeysCtrlProvider.select((async) => async.valueOrNull?[actionId]),
  );
  final keys = custom ?? (hotkeyDefinitionMap[actionId]?.defaultKeys ?? '');
  if (keys.isEmpty) return baseLabel;
  return '$baseLabel (${formatHotkeyForDisplay(keys)})';
}

/// For controls that map to two shortcuts (e.g. speed slower / faster).
String hotkeyTooltipPair(
  WidgetRef ref,
  String actionIdA,
  String actionIdB,
  String baseLabel,
) {
  if (!isDesktop) return baseLabel;
  final pair = ref.watch(
    hotkeysCtrlProvider.select(
      (async) =>
          (a: async.valueOrNull?[actionIdA], b: async.valueOrNull?[actionIdB]),
    ),
  );
  final keysA = pair.a ?? (hotkeyDefinitionMap[actionIdA]?.defaultKeys ?? '');
  final keysB = pair.b ?? (hotkeyDefinitionMap[actionIdB]?.defaultKeys ?? '');
  final a = formatHotkeyForDisplay(keysA);
  final b = formatHotkeyForDisplay(keysB);
  return '$baseLabel ($a / $b)';
}
