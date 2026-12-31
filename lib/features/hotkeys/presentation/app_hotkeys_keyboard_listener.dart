/// Global keyboard shortcuts (web hotkeys parity).
///
/// The listener is deliberately thin: early returns (KeyUp, editable-text
/// focus) plus one dispatch through the ordered command registry — see
/// `application/hotkey_commands.dart`. Every action's gate and execution live
/// in its [HotkeyCommand], next to the logic it calls.
library;

import 'dart:async';

import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkey_command.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkey_commands.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_cheatsheet_open.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_capture_dialog.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_focus_policy.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkeys_help_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppHotkeysKeyboardListener extends ConsumerStatefulWidget {
  const AppHotkeysKeyboardListener({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppHotkeysKeyboardListener> createState() =>
      _AppHotkeysKeyboardListenerState();
}

class _AppHotkeysKeyboardListenerState
    extends ConsumerState<AppHotkeysKeyboardListener> {
  late final bool Function(KeyEvent event) _handler = _onKey;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handler);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handler);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (!mounted) return false;
    if (event is! KeyDownEvent) return false;
    if (hotkeyCaptureActive.value) return false;
    if (primaryFocusBlocksGlobalHotkeys()) return false;

    return dispatchHotkey(
      event: event,
      ctrl: ref.read(hotkeysCtrlProvider.notifier),
      ctx: HotkeyCtx(read: ref.read, listenerContext: context),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(hotkeysHelpDialogRequestProvider, (previous, next) {
      if (!mounted || next == previous) return;
      final navCtx = ref
          .read(appRouterProvider)
          .configuration
          .navigatorKey
          .currentContext;
      if (navCtx == null || !navCtx.mounted) return;
      unawaited(showHotkeysHelpDialog(navCtx));
    });
    return widget.child;
  }
}
