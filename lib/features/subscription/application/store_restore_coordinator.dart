/// One restore session at a time: stream updates and in-flight verifications
/// are tracked until the settle window passes and every tracked future
/// drains, unless the session is cancelled by an account switch or dispose.
library;

import 'dart:async';

import 'package:logging/logging.dart';

import 'package:enjoy_player/core/logging/log.dart';

final Logger _log = logNamed('subscription.iap');

final class StoreRestoreSession {
  int seenUpdates = 0;
  int verifiedCount = 0;
  bool sawError = false;
  bool cancelled = false;
  final Completer<void> firstUpdate = Completer<void>();
  final List<Future<void>> inFlight = <Future<void>>[];

  void noteUpdate() {
    seenUpdates++;
    if (!firstUpdate.isCompleted) {
      firstUpdate.complete();
    }
  }
}

final class StoreRestoreRunResult {
  const StoreRestoreRunResult({
    required this.verifiedCount,
    required this.sawError,
    required this.cancelled,
    required this.launchFailed,
    this.error,
    this.stackTrace,
  });

  final int verifiedCount;
  final bool sawError;
  final bool cancelled;
  final bool launchFailed;
  final Object? error;
  final StackTrace? stackTrace;
}

final class StoreRestoreCoordinator {
  StoreRestoreSession? _activeRestore;

  StoreRestoreSession? get session => _activeRestore;

  void noteUpdate() {
    _activeRestore?.noteUpdate();
  }

  void trackInFlight(Future<void> future) {
    _activeRestore?.inFlight.add(future);
  }

  void recordError() {
    final session = _activeRestore;
    if (session != null) {
      session.sawError = true;
    }
  }

  void cancel() {
    final session = _activeRestore;
    if (session == null) return;
    session.cancelled = true;
    if (!session.firstUpdate.isCompleted) {
      session.firstUpdate.complete();
    }
    _activeRestore = null;
  }

  Future<StoreRestoreRunResult> run({
    required Future<void> Function() launch,
    required Duration settleDuration,
  }) async {
    final session = StoreRestoreSession();
    _activeRestore = session;
    try {
      await launch();
      if (!session.cancelled && session.seenUpdates == 0) {
        await Future.any<void>(<Future<void>>[
          session.firstUpdate.future,
          Future<void>.delayed(settleDuration),
        ]);
      }
      while (!session.cancelled && session.inFlight.isNotEmpty) {
        final batch = List<Future<void>>.of(session.inFlight);
        session.inFlight.clear();
        await Future.wait(batch);
      }
      return StoreRestoreRunResult(
        verifiedCount: session.verifiedCount,
        sawError: session.sawError,
        cancelled: session.cancelled,
        launchFailed: false,
      );
    } catch (e, st) {
      _log.warning('restorePurchases failed', e, st);
      return StoreRestoreRunResult(
        verifiedCount: session.verifiedCount,
        sawError: session.sawError,
        cancelled: session.cancelled,
        launchFailed: true,
        error: e,
        stackTrace: st,
      );
    } finally {
      if (identical(_activeRestore, session)) {
        _activeRestore = null;
      }
    }
  }
}
