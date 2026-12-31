import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// In-memory [HotkeysCtrl] double returning caller-supplied bindings.
class FakeHotkeysCtrl extends HotkeysCtrl {
  FakeHotkeysCtrl([this._bindings = const <String, String>{}]);

  final Map<String, String> _bindings;

  @override
  Future<Map<String, String>> build() async =>
      Map<String, String>.of(_bindings);

  @override
  Future<void> resetBinding(String actionId) async {
    state = AsyncData(Map<String, String>.of(_bindings)..remove(actionId));
  }
}
