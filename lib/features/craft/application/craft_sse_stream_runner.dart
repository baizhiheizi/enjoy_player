/// Runs one Craft SSE stream at a time: cancels the previous session,
/// publishes the provisional streaming entry and step/failure updates, and
/// hands a completed entry to the controller for persistence and autoplay.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/application/craft_stream_session.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';

final _runnerLog = logNamed('craft.sseRunner');

final class CraftSseStreamRunner {
  CraftSseStreamRunner({
    required this.env,
    required this.onStreamDone,
    this.onLongTextHandoff,
  });

  final CraftSessionEnv env;
  final Future<void> Function(CraftEntryModel entry, String ownerId)
  onStreamDone;
  final Future<void> Function(CraftLongTextHandoffEvent event, String ownerId)?
  onLongTextHandoff;

  CraftStreamSession? _session;

  Future<void> run({
    required CraftInputKind inputKind,
    required String initialSourceText,
    required String targetLanguage,
    required Stream<CraftStreamEvent> Function() streamFactory,
    String? originatingUserId,
  }) async {
    final ownerId = originatingUserId ?? env.currentUserId;
    final currentSession = env.guard(ownerId);
    if (!env.isMounted || ownerId == null || env.currentUserId != ownerId) {
      return;
    }
    await _session?.cancel();
    if (!currentSession()) return;
    final initialEntry = pendingCraftStreamEntry(
      inputKind: inputKind,
      sourceText: initialSourceText,
      targetLanguage: targetLanguage,
    );
    env.patchState(
      (state) => state.copyWith(
        streamingEntry: initialEntry,
        streamingStatus: inputKind == CraftInputKind.voice
            ? kCraftStreamStatusTranscribing
            : kCraftStreamStatusRewriting,
        clearFailure: true,
      ),
    );

    final session = CraftStreamSession(
      inputKind: inputKind,
      initialEntry: initialEntry,
      streamFactory: () {
        if (!currentSession()) {
          return const Stream<CraftStreamEvent>.empty();
        }
        return streamFactory();
      },
      onStep: (step) {
        if (!currentSession()) return;
        _onStep(step);
      },
      onFailure: (failure) {
        if (!currentSession()) return;
        _onFailure(failure);
      },
    );
    _session = session;
    try {
      final outcome = await session.run();
      if (!currentSession()) return;

      switch (outcome) {
        case CraftStreamDone(:final entry):
          await onStreamDone(entry, ownerId);
        case CraftStreamLongTextHandoff(:final event):
          env.patchState(
            (state) => state.copyWith(
              clearStreamingEntry: true,
              clearStreamingStatus: true,
            ),
          );
          final handoffHandler = onLongTextHandoff;
          if (handoffHandler != null) {
            await handoffHandler(event, ownerId);
          }
        case CraftStreamIncomplete():
          env.patchState(
            (state) => state.streamingEntry == null
                ? state
                : state.copyWith(
                    clearStreamingEntry: true,
                    clearStreamingStatus: true,
                  ),
          );
      }
    } on Object catch (e, st) {
      _runnerLog.warning('Craft stream setup failed: $e', e, st);
      if (currentSession()) {
        env.patchState(
          (state) => state.copyWith(
            clearStreamingEntry: true,
            clearStreamingStatus: true,
            failure: mapCraftFailure(
              e,
              isVoice: inputKind == CraftInputKind.voice,
            ),
          ),
        );
      }
    }
  }

  /// Stops the active session without publishing a terminal state.
  Future<void> cancel() async {
    await _session?.cancel();
    _session = null;
  }

  void _onStep(CraftStreamStep step) {
    if (!env.isMounted) return;
    env.patchState(
      (state) => state.copyWith(
        streamingEntry: step.entry,
        streamingStatus: step.status,
      ),
    );
  }

  void _onFailure(CraftFailure failure) {
    if (!env.isMounted) return;
    env.patchState(
      (state) => state.copyWith(
        clearStreamingEntry: true,
        clearStreamingStatus: true,
        failure: failure,
      ),
    );
  }
}
