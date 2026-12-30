/// Persisted custom hotkey bindings (Drift settings KV; mirrors web `customBindings`).
///
/// Storage goes through the typed [SettingsKeys.hotkeysCustomBindings] key
/// (per-user DB, JSON object codec); entry validation against the hotkey
/// definitions stays here.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_chord.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_definitions.dart';

part 'hotkeys_ctrl.g.dart';

final _log = logNamed('HotkeysCtrl');

/// Keeps only entries whose action id is known and whose binding string
/// parses; anything else yields no custom bindings.
Map<String, String> _validatedBindings(Map<String, dynamic> decoded) {
  final out = <String, String>{};
  for (final e in decoded.entries) {
    final k = e.key;
    final v = e.value;
    if (v is! String) continue;
    if (!hotkeyDefinitionMap.containsKey(k)) continue;
    if (!isValidHotkeyBindingString(v)) continue;
    out[k] = v;
  }
  return out;
}

bool isValidHotkeyBindingString(String s) {
  try {
    parseHotkeyString(s);
    return true;
  } on FormatException {
    return false;
  }
}

@Riverpod(keepAlive: true)
class HotkeysCtrl extends _$HotkeysCtrl {
  int _bindingsRevision = 0;

  int get bindingsRevision => _bindingsRevision;

  @override
  Future<Map<String, String>> build() async {
    final db = ref.watch(appDatabaseProvider);
    try {
      final decoded = await db.settingsDao.readSetting(
        SettingsKeys.hotkeysCustomBindings,
      );
      _bindingsRevision++;
      return decoded == null ? {} : _validatedBindings(decoded);
    } on Object catch (e, st) {
      _log.warning('load custom hotkey bindings failed: $e', e, st);
      _bindingsRevision++;
      return {};
    }
  }

  /// Custom binding or default from definitions.
  String effectiveKeys(String actionId) {
    final def = hotkeyDefinitionMap[actionId];
    if (def == null) return '';
    final async = state;
    return switch (async) {
      AsyncData(:final value) => value[actionId] ?? def.defaultKeys,
      _ => def.defaultKeys,
    };
  }

  bool hasCustomBinding(String actionId) {
    final async = state;
    return switch (async) {
      AsyncData(:final value) =>
        value[actionId] != null && value[actionId]!.isNotEmpty,
      _ => false,
    };
  }

  Future<void> _persist(Map<String, String> next) async {
    await ref
        .read(appDatabaseProvider)
        .settingsDao
        .writeSetting(SettingsKeys.hotkeysCustomBindings, next);
  }

  /// Returns false if invalid, non-customizable, or conflicting with another action.
  Future<bool> setBinding(String actionId, String binding) async {
    final def = hotkeyDefinitionMap[actionId];
    if (def == null || !def.customizable) return false;
    if (!isValidHotkeyBindingString(binding)) return false;

    final current = await future;
    if (!ref.mounted) return false;
    for (final other in hotkeyDefinitions) {
      if (other.id == actionId) continue;
      final otherBinding = current[other.id] ?? other.defaultKeys;
      if (hotkeyBindingsConflict(binding, otherBinding)) {
        return false;
      }
    }

    final next = Map<String, String>.from(current);
    next[actionId] = binding;
    await _persist(next);
    if (!ref.mounted) return false;
    _bindingsRevision++;
    state = AsyncData(next);
    return true;
  }

  Future<void> resetBinding(String actionId) async {
    final def = hotkeyDefinitionMap[actionId];
    if (def == null || !def.customizable) return;
    final current = await future;
    if (!ref.mounted) return;
    if (!current.containsKey(actionId)) return;
    final next = Map<String, String>.from(current)..remove(actionId);
    await _persist(next);
    if (!ref.mounted) return;
    _bindingsRevision++;
    state = AsyncData(next);
  }

  Future<void> resetAllBindings() async {
    await _persist({});
    if (!ref.mounted) return;
    _bindingsRevision++;
    state = const AsyncData({});
  }
}
