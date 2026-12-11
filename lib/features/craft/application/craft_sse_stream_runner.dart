/// Runs one Craft SSE stream at a time: cancels the previous session,
/// publishes the provisional streaming entry and step/failure updates, and
/// hands a completed entry to the controller for persistence and autoplay.
///
/// A PORO over a narrow scope seam — closures over live state reads/writes
/// and the done-callback, never a raw `Ref`. Mounted and account-switch
/// gating stays inside the runner's callbacks.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_stream_session.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';

final _runnerLog = logNamed('craft.sseRunner');

/// The state + dependency seam between [CraftSseStreamRunner] and the
/// owning controller: closures the controller binds to its own live state
/// — never a raw `Ref`.
final class CraftSseStreamScope {
  CraftSseStreamScope({
    required this.isMounted,
    required this.readCurrentUserId,
    required this.readState,
    required this.updateState,
    required this.onStreamDone,
  });

  /// Whether the controller is still mounted; the runner skips
  /// non-state side effects when it is not.
  final bool Function() isMounted;

  final String? Function() readCurrentUserId;

  final CraftEntriesState Function() readState;

  /// Applies [patch] to the live state; mounted-gating is controller policy.
  final void Function(
    CraftEntriesState Function(CraftEntriesState current) patch,
  )
  updateState;

  /// Persists a completed [entry] for [ownerId], publishes the cleared
  /// streaming state, and kicks off autoplay.
  final Future<void> Function(CraftEntryModel entry, String ownerId)
  onStreamDone;
}

final class CraftSseStreamRunner {
  CraftSseStreamRunner({required this.scope});

  final CraftSseStreamScope scope;

  CraftStreamSession? _session;

  Future<void> run({
    required CraftInputKind inputKind,
    required String initialSourceText,
    required Stream<CraftStreamEvent> Function() streamFactory,
    String? originatingUserId,
  }) async {
    final ownerId = originatingUserId ?? scope.readCurrentUserId();
    if (!scope.isMounted() ||
        ownerId == null ||
        scope.readCurrentUserId() != ownerId) {
      return;
    }
    await _session?.cancel();
    if (!scope.isMounted() || scope.readCurrentUserId() != ownerId) return;
    final initialEntry = pendingCraftStreamEntry(
      inputKind: inputKind,
      sourceText: initialSourceText,
      targetLanguage: scope.readState().targetLanguage,
    );
    scope.updateState(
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
        if (!scope.isMounted() || scope.readCurrentUserId() != ownerId) {
          return const Stream<CraftStreamEvent>.empty();
        }
        return streamFactory();
      },
      onStep: (step) {
        if (!scope.isMounted() || scope.readCurrentUserId() != ownerId) return;
        _onStep(step);
      },
      onFailure: (failure) {
        if (!scope.isMounted() || scope.readCurrentUserId() != ownerId) return;
        _onFailure(failure);
      },
    );
    _session = session;
    try {
      final outcome = await session.run();
      if (!scope.isMounted() || scope.readCurrentUserId() != ownerId) return;

      switch (outcome) {
        case CraftStreamDone(:final entry):
          await scope.onStreamDone(entry, ownerId);
        case CraftStreamIncomplete():
          if (scope.readState().streamingEntry != null) {
            scope.updateState(
              (state) => state.copyWith(
                clearStreamingEntry: true,
                clearStreamingStatus: true,
              ),
            );
          }
      }
    } on Object catch (e, st) {
      _runnerLog.warning('Craft stream setup failed: $e', e, st);
      if (scope.isMounted() && scope.readCurrentUserId() == ownerId) {
        scope.updateState(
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
    if (!scope.isMounted()) return;
    scope.updateState(
      (state) => state.copyWith(
        streamingEntry: step.entry,
        streamingStatus: step.status,
      ),
    );
  }

  void _onFailure(CraftFailure failure) {
    if (!scope.isMounted()) return;
    scope.updateState(
      (state) => state.copyWith(
        clearStreamingEntry: true,
        clearStreamingStatus: true,
        failure: failure,
      ),
    );
  }
}
