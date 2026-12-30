/// Root Riverpod observer that logs provider failures with redaction.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/logging/log_redaction.dart';

final Logger _riverpodLog = logNamed('riverpod');

/// Logs every failed provider emission without leaking unredacted error text.
final class AppProviderObserver extends ProviderObserver {
  const AppProviderObserver();

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    final providerName =
        context.provider.name ?? context.provider.runtimeType.toString();
    final safeMessage = redactLogLine(error.toString());
    _riverpodLog.warning(
      'provider failed: $providerName (${error.runtimeType}): $safeMessage',
      null,
      stackTrace,
    );
  }
}
