/// Platform seam over `package:audio_session`'s [AudioSession].
library;

import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';

import 'package:enjoy_player/core/logging/log.dart';

final _log = logNamed('audioFocus');

const AudioSessionConfiguration kPlaybackAudioSessionConfig =
    AudioSessionConfiguration.speech();

final AudioSessionConfiguration kRecordingAudioSessionConfig =
    AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
      avAudioSessionCategoryOptions:
          AVAudioSessionCategoryOptions.defaultToSpeaker |
          AVAudioSessionCategoryOptions.allowBluetooth |
          AVAudioSessionCategoryOptions.allowBluetoothA2dp,
      avAudioSessionMode: AVAudioSessionMode.spokenAudio,
      androidAudioAttributes: const AndroidAudioAttributes(
        contentType: AndroidAudioContentType.speech,
        usage: AndroidAudioUsage.voiceCommunication,
      ),
      androidAudioFocusGainType:
          AndroidAudioFocusGainType.gainTransientExclusive,
      androidWillPauseWhenDucked: true,
    );

/// Abstraction over OS audio session APIs for deterministic tests.
abstract interface class AudioSessionAdapter {
  Future<void> configurePlayback();
  Future<void> configureRecording();
  Future<bool> setActive(bool active);
  Stream<AudioInterruptionEvent> get interruptions;
  Stream<void> get becomingNoisy;
  Future<void> dispose();
}

/// Default adapter backed by `audio_session`, safely inert on desktop/tests.
final class PlatformAudioSessionAdapter implements AudioSessionAdapter {
  Future<AudioSession?>? _sessionFuture;
  final StreamController<AudioInterruptionEvent> _interruptionsController =
      StreamController<AudioInterruptionEvent>.broadcast();
  final StreamController<void> _noisyController =
      StreamController<void>.broadcast();
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _noisySub;

  bool get _supportsMobileSession => Platform.isAndroid || Platform.isIOS;

  Future<AudioSession?> _getSession() {
    if (!_supportsMobileSession) return Future<AudioSession?>.value(null);
    return _sessionFuture ??= _openSession();
  }

  Future<AudioSession?> _openSession() async {
    try {
      final session = await AudioSession.instance;
      _attachStreams(session);
      return session;
    } on MissingPluginException {
      return null;
    } on UnsupportedError {
      return null;
    } on PlatformException catch (e, st) {
      _log.fine('audio session unavailable', e, st);
      return null;
    }
  }

  void _attachStreams(AudioSession session) {
    _interruptionSub ??= session.interruptionEventStream.listen(
      (event) {
        if (!_interruptionsController.isClosed) {
          _interruptionsController.add(event);
        }
      },
      onError: (Object e, StackTrace st) {
        _log.fine('audio interruption stream error', e, st);
      },
    );
    _noisySub ??= session.becomingNoisyEventStream.listen(
      (_) {
        if (!_noisyController.isClosed) _noisyController.add(null);
      },
      onError: (Object e, StackTrace st) {
        _log.fine('becoming-noisy stream error', e, st);
      },
    );
  }

  @override
  Future<void> configurePlayback() async {
    final session = await _getSession();
    if (session == null) return;
    await _runGuarded(
      () => session.configure(kPlaybackAudioSessionConfig),
      'configurePlayback',
    );
  }

  @override
  Future<void> configureRecording() async {
    final session = await _getSession();
    if (session == null) return;
    await _runGuarded(
      () => session.configure(kRecordingAudioSessionConfig),
      'configureRecording',
    );
  }

  @override
  Future<bool> setActive(bool active) async {
    final session = await _getSession();
    if (session == null) return true;
    return await _runGuarded(
          () => session.setActive(active),
          'setActive($active)',
        ) ??
        false;
  }

  Future<T?> _runGuarded<T>(Future<T> Function() action, String label) async {
    try {
      return await action();
    } on MissingPluginException {
      return null;
    } on UnsupportedError {
      return null;
    } on PlatformException catch (e, st) {
      _log.warning('audio session $label failed', e, st);
      return null;
    }
  }

  @override
  Stream<AudioInterruptionEvent> get interruptions {
    if (_supportsMobileSession) {
      unawaited(_getSession());
    }
    return _interruptionsController.stream;
  }

  @override
  Stream<void> get becomingNoisy {
    if (_supportsMobileSession) {
      unawaited(_getSession());
    }
    return _noisyController.stream;
  }

  @override
  Future<void> dispose() async {
    await _interruptionSub?.cancel();
    _interruptionSub = null;
    await _noisySub?.cancel();
    _noisySub = null;
    await Future.wait([
      if (!_interruptionsController.isClosed) _interruptionsController.close(),
      if (!_noisyController.isClosed) _noisyController.close(),
    ]);
  }
}
