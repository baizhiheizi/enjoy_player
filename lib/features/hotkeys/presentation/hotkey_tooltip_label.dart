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
