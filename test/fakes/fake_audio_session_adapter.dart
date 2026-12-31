import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';

/// Controllable [AudioSessionAdapter] double for audio-focus and lifecycle tests.
final class FakeAudioSessionAdapter implements AudioSessionAdapter {
  FakeAudioSessionAdapter({this.closeOnDispose = false});

  final bool closeOnDispose;
  final interruptionsController =
      StreamController<AudioInterruptionEvent>.broadcast();
  final noisyController = StreamController<void>.broadcast();
  final events = <String>[];

  bool setActiveResult = true;
  Completer<bool>? pendingSetActiveTrue;
  Completer<void>? setActiveTrueEntered;
  Completer<void>? pendingConfigureRecording;
  Completer<void>? configureRecordingEntered;

  @override
  Future<void> configurePlayback() async {
    events.add('configurePlayback');
  }

  @override
  Future<void> configureRecording() async {
    events.add('configureRecording');
    configureRecordingEntered?.complete();
    final pending = pendingConfigureRecording;
    if (pending != null) {
      pendingConfigureRecording = null;
      await pending.future;
    }
  }

  @override
  Future<bool> setActive(bool active) async {
    events.add('setActive($active)');
    if (active) {
      setActiveTrueEntered?.complete();
      final pending = pendingSetActiveTrue;
      if (pending != null) {
        pendingSetActiveTrue = null;
        return pending.future;
      }
      return setActiveResult;
    }
    return true;
  }

  @override
  Stream<AudioInterruptionEvent> get interruptions =>
      interruptionsController.stream;

  @override
  Stream<void> get becomingNoisy => noisyController.stream;

  @override
  Future<void> dispose() async {
    if (closeOnDispose) {
      await close();
    }
  }

  Future<void> close() async {
    await interruptionsController.close();
    await noisyController.close();
  }
}
