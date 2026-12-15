/// Background token revalidation with single delayed retry on transient errors.
library;

import 'dart:async';

import 'package:logging/logging.dart';

final class AuthSessionRevalidator {
  AuthSessionRevalidator({
    required this.refreshSession,
    required this.hasAccessToken,
    required this.readOnSessionLost,
    required this.log,
  });

  final Future<bool> Function() refreshSession;
  final Future<bool> Function() hasAccessToken;
  final void Function()? Function() readOnSessionLost;
  final Logger log;

  /// Upper bound for one background refresh attempt; matches the 15 s the
  /// auth feature already uses for `profile_practice_stats_provider`.
  static const Duration backgroundRefreshTimeout = Duration(seconds: 15);

  /// Delay before the single retry of a transient background refresh failure.
  static const Duration backgroundRefreshRetryDelay = Duration(seconds: 30);

  Future<void>? inFlight;

  void start() {
    final future = revalidateInBackground();
    inFlight = future;
    unawaited(future);
  }

  /// Refreshes the expired token behind the signed-in first frame.
  ///
  /// Contract:
  /// - refresh succeeds: tokens are rotated, session stays;
  /// - refresh refused and the stored access token was cleared (401/403):
  ///   `onSessionLost` fires;
  /// - transient failure — network error, timeout, or 5xx — leaves the
  ///   stored access token intact: one delayed retry runs, then the session
  ///   stays as-is; the 401-refresh interceptor on the next API call is the
  ///   recovery path (see `registerOn401RefreshCallback`).
  Future<void> revalidateInBackground({bool allowRetry = true}) async {
    try {
      final refreshed = await refreshSession().timeout(
        backgroundRefreshTimeout,
      );
      if (refreshed) return;
      if (await hasAccessToken()) {
        await _retryTransientRevalidation(allowRetry);
        return;
      }
      log.info('session revoked during background revalidation');
      readOnSessionLost()?.call();
    } on TimeoutException catch (e) {
      log.warning('background session revalidation timed out', e);
      await _retryTransientRevalidation(allowRetry);
    } catch (e, st) {
      log.warning('background session revalidation failed', e, st);
    }
  }

  Future<void> _retryTransientRevalidation(bool allowRetry) async {
    if (!allowRetry) return;
    await Future<void>.delayed(backgroundRefreshRetryDelay);
    await revalidateInBackground(allowRetry: false);
  }
}
