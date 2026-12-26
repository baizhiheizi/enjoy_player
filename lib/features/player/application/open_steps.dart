/// Generation-guarded step runner for player open and engine swap choreography.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';

final _openLog = logNamed('PlayerOpenCoordinator');

/// Control-flow exception thrown by [OpenSteps] when the guarded open
/// generation is superseded.
class OpenSupersededException implements Exception {
  const OpenSupersededException(this.step);

  final String step;

  @override
  String toString() => 'OpenSupersededException($step)';
}

/// Generation-guarded step runner for the open and swap choreography.
class OpenSteps {
  OpenSteps({required this.isStale, this.logWarning});

  final bool Function() isStale;
  final void Function(String message)? logWarning;

  /// Runs [step] and throws [OpenSupersededException] if [isStale] flips
  /// before or during the await (after running optional [onSuperseded]).
  Future<T> run<T>(
    String what,
    Future<T> Function() step, {
    Future<void> Function()? onSuperseded,
  }) async {
    if (isStale()) throw OpenSupersededException(what);
    final result = await step();
    if (isStale()) {
      if (onSuperseded != null) await onSuperseded();
      throw OpenSupersededException(what);
    }
    return result;
  }

  /// [run] bounded by [limit]; logs and swallows [TimeoutException] so a wedged
  /// post-open command cannot hold the open indefinitely.
  Future<void> runBounded(
    String what,
    Future<void> Function() step, {
    Duration limit = kEngineCommandTimeout,
    Future<void> Function()? onSuperseded,
  }) {
    return run<void>(what, () async {
      try {
        await step().timeout(limit);
      } on TimeoutException {
        (logWarning ?? _openLog.warning)(
          '$what timed out after $limit (engine event pump wedged?); '
          'continuing without it',
        );
      }
    }, onSuperseded: onSuperseded);
  }
}
