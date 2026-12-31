/// Provides [AppDatabase] for the current auth session (per-user SQLite file).
library;

import 'dart:async';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/device_global_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'device_global_database_provider.dart';

part 'app_database_provider.g.dart';

/// The [AppDatabase] that owns [key], picked from the key's declared
/// [SettingsScope].
AppDatabase settingsDatabaseFor(Ref ref, SettingKey<dynamic> key) {
  return key.scope == SettingsScope.device
      ? ref.watch(deviceGlobalAppDatabaseProvider)
      : ref.watch(appDatabaseProvider);
}

/// Signed-in user's Drift file base name, or `null` when unauthenticated.
String? _signedInSessionDbBaseName(AsyncValue<AuthState> auth) {
  return auth.when(
    data: (state) {
      if (state is AuthSignedIn && state.profile.id.isNotEmpty) {
        final safe = sanitizeUserIdForDbName(state.profile.id);
        return '${AppDatabase.deviceGlobalDatabaseName}_$safe';
      }
      return null;
    },
    loading: () => null,
    error: (Object? error, StackTrace stackTrace) => null,
  );
}

/// Per-user library + prefs (`enjoy_player_<userId>`). Requires sign-in
/// (ADR-0031 login-only access); use [deviceGlobalAppDatabaseProvider] for
/// device-global settings.
@Riverpod(keepAlive: true)
AppDatabase appDatabase(Ref ref) {
  final sessionName = ref.watch(
    authCtrlProvider.select(_signedInSessionDbBaseName),
  );
  if (sessionName == null) {
    throw StateError(
      'appDatabaseProvider requires AuthSignedIn; '
      'use deviceGlobalAppDatabaseProvider for device-global settings.',
    );
  }

  final existing = userSessionDatabases.peek(sessionName);
  if (existing != null) {
    ref.onDispose(() {
      unawaited(userSessionDatabases.remove(sessionName)?.close());
    });
    return existing;
  }

  final db = AppDatabase(name: sessionName);
  userSessionDatabases.put(sessionName, db);
  ref.onDispose(() {
    unawaited(userSessionDatabases.remove(sessionName)?.close());
  });
  return db;
}
