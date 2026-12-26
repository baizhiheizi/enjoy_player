/// Whether the keyboard shortcuts cheatsheet dialog is currently shown and
/// toggle requests raised by global hotkey commands.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final ValueNotifier<bool> hotkeysCheatsheetOpen = ValueNotifier<bool>(false);

/// Incrementing pulse observed by the keyboard listener to open the cheatsheet
/// dialog without coupling hotkey commands to presentation widgets.
class HotkeysHelpDialogRequest extends Notifier<int> {
  @override
  int build() => 0;

  void pulse() => state++;
}

final hotkeysHelpDialogRequestProvider =
    NotifierProvider<HotkeysHelpDialogRequest, int>(
      HotkeysHelpDialogRequest.new,
    );
