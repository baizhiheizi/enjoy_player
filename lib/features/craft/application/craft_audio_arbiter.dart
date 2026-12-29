import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';

extension CraftAudioReadiness on CraftEntriesState {
  bool get voiceBusy => isCapturing || isStartingCapture;
  bool get echoBusy =>
      recordingEchoEntryId != null || startingEchoEntryId != null;
  bool get captureBusy => voiceBusy || echoBusy;
  bool get canPlayCard => !captureBusy && streamingEntry == null;
  bool get canPreviewTake => !captureBusy;
  bool get canAssessTake => !captureBusy && assessingEchoEntryId == null;
  bool get textBlocked =>
      streamingEntry != null ||
      isRoutingLongText ||
      isPreparingDraft ||
      longAudioPhase != null ||
      longPassageAction != null;
  bool get voiceBlocked => echoBusy || textBlocked;
  bool canToggleEcho(String id) =>
      !voiceBusy &&
      assessingEchoEntryId == null &&
      (startingEchoEntryId == null || startingEchoEntryId == id) &&
      (recordingEchoEntryId == null || recordingEchoEntryId == id);
}

final class CraftAudioArbiter {
  CraftAudioArbiter({
    required this._state,
    required this._pausedId,
    required this._stopCard,
    required this._stopTake,
    required this._capturing,
  });
  final CraftEntriesState Function() _state;
  final String? Function() _pausedId;
  final Future<void> Function() _stopCard;
  final Future<void> Function() _stopTake;
  final bool Function() _capturing;

  double continuationSpeed(String id) {
    final state = _state();
    return id == state.playingEntryId || id == _pausedId()
        ? state.playingSpeed
        : 1;
  }

  Future<bool> beforeCard() async {
    if (_capturing() || !_state().canPlayCard) return false;
    await _stopTake();
    return !_capturing();
  }

  Future<void> beforePreview() => _stopCard();
  Future<void> beforeCapture() async {
    await _stopCard();
    await _stopTake();
  }

  Future<void> stopEntry(
    String id,
    Future<void> Function(String) cancelEcho,
  ) async {
    final state = _state();
    if (state.playingEntryId == id || _pausedId() == id) await _stopCard();
    if (state.playingTakeEntryId == id) await _stopTake();
    if (state.recordingEchoEntryId == id || state.startingEchoEntryId == id) {
      await cancelEcho(id);
    }
  }
}
