/// Position/duration stream subscriptions, echo enforcement, and session persistence.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/player/application/echo_enforcer.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/highlight_gap_skipper.dart';
import 'package:enjoy_player/features/player/application/playback_session_persister.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/position_buckets.dart';
import 'package:enjoy_player/features/player/application/word_loop_enforcer.dart';
import 'package:enjoy_player/features/player/application/word_practice_session.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _positionLog = logNamed('PlayerPositionTracker');

/// Manages engine position/duration listeners for one open generation.
///
/// Echo *enforcement* runs on every position event via [_echoEnforcer]
/// (single-flight inside); the heavy session emit + persistence stays on the
/// 400 ms bucket so the recorded clip window lines up across runs.
class PlayerPositionTracker {
  PlayerPositionTracker({
    required this.ref,
    required this.getEngine,
    required this.getSession,
    required this.setSession,
    required this.currentOpenGeneration,
  });

  final Ref ref;
  final PlayerEngine Function() getEngine;
  final PlaybackSession? Function() getSession;
  final void Function(PlaybackSession? next) setSession;
  final int Function() currentOpenGeneration;

  late final EchoEnforcer _echoEnforcer = EchoEnforcer(
    ref: ref,
    getEngine: getEngine,
    getSession: getSession,
    getLines: () {
      final mediaId = getSession()?.mediaId;
      if (mediaId == null) return null;
      return ref.read(transcriptLinesForMediaProvider(mediaId)).value;
    },
  );

  late final WordLoopEnforcer _wordLoopEnforcer = WordLoopEnforcer(
    ref: ref,
    getEngine: getEngine,
    getSession: getSession,
  );

  late final HighlightGapSkipper _highlightGapSkipper = HighlightGapSkipper(
    ref: ref,
    getEngine: getEngine,
    getSession: getSession,
  );

  /// The single-flight echo enforcement coordinator. [PlayerController.seekTo]
  /// routes the proactive seek clamp through here so it serializes against the
  /// reactive per-tick path.
  EchoEnforcer get echoEnforcer => _echoEnforcer;

  HighlightGapSkipper get highlightGapSkipper => _highlightGapSkipper;

  int? _subscribedGeneration;
  String? _subscribedMediaId;
  WordPracticeSessionProvider? _wordPracticeSession;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  int? _lastPositionEmitBucket;

  /// Detaches and cancels the live engine subscriptions.
  ///
  /// Cancels without awaiting and nulls the fields synchronously, so
  /// [subscribe] can drop a stale pair before installing a fresh one without
  /// the async cancel re-nulling the new fields.
  void _detachSubscriptions() {
    unawaited(_positionSub?.cancel());
    unawaited(_durationSub?.cancel());
    _positionSub = null;
    _durationSub = null;
    _lastPositionEmitBucket = null;
  }

  Future<void> cancel() async {
    _detachSubscriptions();
    _echoEnforcer.reset();
    _wordLoopEnforcer.reset();
    _highlightGapSkipper.reset();
    final mediaId = _subscribedMediaId;
    _subscribedMediaId = null;
    if (mediaId != null &&
        ref.mounted &&
        ref.read(wordPracticeSessionProvider(mediaId).exists)) {
      ref.read(wordPracticeSessionProvider(mediaId).notifier).clearAll();
    }
  }

  void subscribe({
    required int openGeneration,
    required String mediaId,
    required String dexieTargetType,
  }) {
    _detachSubscriptions();
    _subscribedGeneration = openGeneration;
    _subscribedMediaId = mediaId;
    _wordPracticeSession = wordPracticeSessionProvider(mediaId);
    _lastPositionEmitBucket = null;

    const positionBucketMs = kPositionBucketSessionEmitMs;
    _positionSub = getEngine().position.listen(
      (pos) {
        if (_subscribedGeneration != currentOpenGeneration()) return;
        final seconds = pos.inMilliseconds / 1000.0;

        final echoActive = ref.read(echoModeProvider).active;
        final session = _wordPracticeSession;
        final wordLoopActive =
            session != null &&
            ref.read(session.exists) &&
            ref.read(session).isLooping;
        if (echoActive || wordLoopActive) {
          _highlightGapSkipper.reset();
          final wordLoop = wordLoopActive
              ? _wordLoopEnforcer.inspectTick(pos.inMilliseconds)
              : (needsRun: false, skipEcho: false);
          final echoNeedsRun =
              echoActive &&
              !wordLoop.skipEcho &&
              _echoEnforcer.needsEnforcement(seconds);
          if (wordLoop.needsRun || echoNeedsRun) {
            unawaited(() async {
              try {
                final skipEcho =
                    wordLoopActive &&
                    await _wordLoopEnforcer.enforceTick(pos.inMilliseconds);
                if (skipEcho) return;
                await _echoEnforcer.enforceTick(seconds);
              } catch (e, st) {
                _positionLog.warning(
                  'loop/echo enforcement tick failed',
                  e,
                  st,
                );
              }
            }());
          }
        } else if (_highlightGapSkipper.needsEnforcement(seconds)) {
          unawaited(() async {
            try {
              await _highlightGapSkipper.enforceTick(seconds);
            } catch (e, st) {
              _positionLog.warning(
                'highlight gap-skip enforcement tick failed',
                e,
                st,
              );
            }
          }());
        }

        final bucket = pos.inMilliseconds ~/ positionBucketMs;
        final prevSec = getSession()?.currentTimeSeconds;
        final likelySeek =
            prevSec != null &&
            (seconds - prevSec).abs() > kLikelySeekDeltaSeconds;
        if (!likelySeek && bucket == _lastPositionEmitBucket) {
          return;
        }
        _lastPositionEmitBucket = bucket;

        setSession(
          getSession()?.copyWith(
            currentTimeSeconds: seconds,
            lastActiveAt: DateTime.now(),
          ),
        );
        final s = getSession();
        if (s != null) {
          ref
              .read(playbackSessionPersisterProvider)
              .schedule(
                mediaId: mediaId,
                dexieTargetType: dexieTargetType,
                session: s,
              );
        }
      },
      onError: (Object e, StackTrace st) {
        _positionLog.warning('engine position stream errored', e, st);
      },
    );

    _durationSub = getEngine().duration.listen(
      (d) async {
        if (_subscribedGeneration != currentOpenGeneration()) return;
        if (d <= Duration.zero) return;
        final newSec = d.inMilliseconds / 1000.0;
        final prevSec = getSession()?.durationSeconds;
        if (prevSec != null &&
            (newSec - prevSec).abs() < kDurationEpsilonSeconds) {
          return;
        }
        final sec = d.inMilliseconds ~/ 1000;
        setSession(getSession()?.copyWith(durationSeconds: newSec));
        try {
          await ref
              .read(mediaLibraryRepositoryProvider)
              .patchMediaDurationIfZero(mediaId, sec);
        } catch (e, st) {
          _positionLog.warning('duration backfill write failed', e, st);
        }
      },
      onError: (Object e, StackTrace st) {
        _positionLog.warning('engine duration stream errored', e, st);
      },
    );
  }
}
