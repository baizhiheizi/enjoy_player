/// Bootstrap automatic sync when the user session is active.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

part 'sync_controller.g.dart';

final _log = logNamed('sync');

@Riverpod(keepAlive: true)
class SyncCtrl extends _$SyncCtrl {
  Timer? _periodic;
  AppLifecycleListener? _lifecycleListener;

  @override
  int build() {
    _lifecycleListener = AppLifecycleListener(onResume: kickDrain);
    ref.onDispose(() {
      _lifecycleListener?.dispose();
      _lifecycleListener = null;
      _periodic?.cancel();
      _periodic = null;
    });

    ref.listen(accountSessionCtrlProvider, (_, next) {
      _periodic?.cancel();
      _periodic = null;
      if (next.userId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (ref.mounted && next.isCurrent) unawaited(_onSignedIn(next));
        });
      }
    });
    final session = ref.read(accountSessionCtrlProvider);
    if (session.userId != null) {
      unawaited(
        Future<void>.delayed(Duration.zero, () {
          if (ref.mounted && session.isCurrent) unawaited(_onSignedIn(session));
        }),
      );
    }
    return 0;
  }

  Future<void> _onSignedIn(AccountSession session) async {
    try {
      await Future<void>.delayed(Duration.zero);
      if (!ref.mounted || !session.isCurrent) return;
      final result = await ref
          .read(syncEngineProvider)
          .fullSync(const SyncOptions());
      await _persistLastFullSyncTimestamp(result, session);
    } catch (e, st) {
      _log.warning('fullSync on sign-in failed', e, st);
    }

    if (!ref.mounted || !session.isCurrent) return;
    _periodic?.cancel();
    _periodic = Timer.periodic(const Duration(minutes: 5), (_) {
      unawaited(_periodicDrain());
    });
  }

  Future<void> _periodicDrain() async {
    final session = ref.read(accountSessionCtrlProvider);
    if (session.userId == null) return;
    if (!_isAppResumed) {
      _log.fine('periodic sync drain skipped: app is not in foreground');
      return;
    }
    try {
      final result = await ref
          .read(syncEngineProvider)
          .fullSync(const SyncOptions());
      await _persistLastFullSyncTimestamp(result, session);
    } catch (e, st) {
      _log.warning('periodic sync drain failed', e, st);
    }
  }

  /// Pulls vocabulary items + contexts from the server without draining the
  /// upload queue. Signed-out callers get a failed result instead of a
  /// network call; a thrown pull is reported as one failed unit.
  Future<SyncResult> pullVocabulary() =>
      _runVocabularyPull(() => ref.read(syncEngineProvider).pullVocabulary());

  /// Resets vocabulary cursors and pulls the full server word book without
  /// draining the upload queue or mirroring remote media.
  Future<SyncResult> pullVocabularyFresh() => _runVocabularyPull(
    () => ref.read(syncEngineProvider).pullVocabularyFresh(),
  );

  Future<SyncResult> _runVocabularyPull(
    Future<SyncResult> Function() run,
  ) async {
    if (ref.read(accountSessionCtrlProvider).userId == null) {
      return const SyncResult(
        success: false,
        synced: 0,
        failed: 0,
        errors: ['Signed out'],
      );
    }
    try {
      return await run();
    } catch (e, st) {
      _log.warning('pullVocabulary failed', e, st);
      return const SyncResult(
        success: false,
        synced: 0,
        failed: 1,
        errors: ['vocabulary pull failed'],
      );
    }
  }

  /// Whether the app is currently in the foreground. `null` is treated as
  /// "resumed" so platforms that do not publish a lifecycle state still drain.
  bool get _isAppResumed {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  /// Non-blocking queue drain when already signed in.
  void kickDrain() {
    if (ref.read(accountSessionCtrlProvider).userId == null) return;
    unawaited(() async {
      try {
        await ref.read(syncEngineProvider).processQueue(const SyncOptions());
      } catch (e, st) {
        _log.warning('kickDrain failed', e, st);
      }
    }());
  }

  /// Triggers a queue drain when network connectivity returns.
  void triggerConnectivityResume() {
    if (ref.read(accountSessionCtrlProvider).userId == null) return;
    unawaited(() async {
      try {
        await ref.read(syncEngineProvider).triggerConnectivityResume();
      } catch (e, st) {
        _log.warning('triggerConnectivityResume failed', e, st);
      }
    }());
  }

  Future<SyncResult> triggerSync({bool resetFailed = false}) async {
    if (ref.read(accountSessionCtrlProvider).userId == null) {
      return const SyncResult(
        success: false,
        synced: 0,
        failed: 0,
        errors: ['Signed out'],
      );
    }
    final session = ref.read(accountSessionCtrlProvider);
    final result = await ref
        .read(syncEngineProvider)
        .fullSync(SyncOptions(resetFailed: resetFailed));
    await _persistLastFullSyncTimestamp(result, session);
    return result;
  }

  Future<void> _persistLastFullSyncTimestamp(
    SyncResult result,
    AccountSession session,
  ) async {
    if (!ref.mounted || !session.isCurrent) return;
    if (!result.success) return;
    try {
      await ref
          .read(appDatabaseProvider)
          .settingsDao
          .writeSetting(
            SettingsKeys.syncLastFullSyncAt,
            DateTime.now().toUtc().toIso8601String(),
          );
      if (!ref.mounted || !session.isCurrent) return;
      ref.invalidate(syncLastFullSyncAtProvider);
    } catch (e, st) {
      _log.warning('persist sync.last_full_sync_at failed', e, st);
    }
  }
}
