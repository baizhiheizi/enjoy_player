/// Shared busy, generation, and user-identity guards for Craft capture
/// coordinators.
library;

import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';

bool craftIsEchoCaptureBusy(
  CraftEntriesState state, {
  required bool isStoppingEcho,
  required bool isStoppingVoice,
}) =>
    state.recordingEchoEntryId != null ||
    state.startingEchoEntryId != null ||
    state.assessingEchoEntryId != null ||
    isStoppingEcho ||
    state.isCapturing ||
    state.isStartingCapture ||
    isStoppingVoice;

bool craftIsVoiceCaptureBusy(
  CraftEntriesState state, {
  required bool isStoppingVoice,
  required bool isStoppingEcho,
}) =>
    state.isCapturing ||
    state.isStartingCapture ||
    isStoppingVoice ||
    state.recordingEchoEntryId != null ||
    state.startingEchoEntryId != null ||
    isStoppingEcho;

final class CraftCaptureGuard {
  int _generation = 0;
  String? _captureUserId;

  int get generation => _generation;
  String? get captureUserId => _captureUserId;

  int begin({String? userId}) {
    _captureUserId = userId;
    return ++_generation;
  }

  int bumpGeneration() => ++_generation;

  void clearUser() {
    _captureUserId = null;
  }

  bool isGenerationCurrent(
    int generation, {
    required bool Function() isMounted,
  }) => isMounted() && generation == _generation;
}
