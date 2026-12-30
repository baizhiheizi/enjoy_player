/// media_kit playback engine for local files and generic HTTP(S) (ADR-0003).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show Listenable, visibleForTesting;
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart';

import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/media_kit_init.dart';
import 'package:enjoy_player/data/files/security_scoped_bookmark.dart';
import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_stage_attach_handle.dart';
import 'package:enjoy_player/features/player/application/player_engine_capabilities.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/core/media/playable_source.dart';

void _noop() {}

/// Single [mk.Player] instance — ADR-0003 / ADR-0015.
///
/// The native mpv player is constructed lazily on first access (not in the
/// constructor) so swapping between YouTube and local media does not stall the
/// main isolate with an unnecessary native allocation (issue #283, P8).
class MediaKitPlayerEngine
    implements PlayerEngine, PosterCapture, SubtitleTrackControl {
  MediaKitPlayerEngine({
    @visibleForTesting mk.Player Function()? playerFactory,
    @visibleForTesting void Function()? ensureInitialized,
    @visibleForTesting bool? useProcessAudioFocus,
    AudioFocusCoordinator? audioFocus,
    bool? enableHardwareAcceleration,
  }) : _playerFactory = playerFactory ?? mk.Player.new,
       _ensureInitialized =
           ensureInitialized ??
           (playerFactory == null ? ensureMediaKitInitialized : _noop),
       _audioFocus = audioFocus,
       _useProcessAudioFocus =
           useProcessAudioFocus ??
           (audioFocus == null && playerFactory == null),
       _enableHardwareAccelerationOverride = enableHardwareAcceleration;

  final mk.Player Function() _playerFactory;
  final void Function() _ensureInitialized;
  final AudioFocusCoordinator? _audioFocus;
  final bool _useProcessAudioFocus;
  final bool? _enableHardwareAccelerationOverride;
  mk.Player? __player;
  void Function()? _unregisterAudioFocus;
  bool _audioFocusRegistered = false;

  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _durationController =
      StreamController<Duration>.broadcast();
  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();
  final StreamController<bool> _bufferingController =
      StreamController<bool>.broadcast();
  final StreamController<void> _completedController =
      StreamController<void>.broadcast();
  final List<StreamSubscription<Object?>> _playerStreamSubs = [];
  bool _disposed = false;
  int _openGen = 0;
  Future<void>? _disposeFuture;

  /// Stage attach handle shared with `MediaKitVideoStage`.
  final MediaKitStageAttachHandle stageAttachHandle =
      MediaKitStageAttachHandle();

  /// Whether [prepareNativeBackend] has approved native allocation.
  bool get nativeBackendAllowed => stageAttachHandle.nativeBackendAllowed;

  /// Fires when [nativeBackendAllowed] flips to `true` so an already-mounted
  /// stage rebuilds and mounts [Video] immediately.
  Listenable get nativeBackendAllowedListenable =>
      stageAttachHandle.nativeBackendAllowedListenable;

  AudioFocusCoordinator? get _activeAudioFocus =>
      _audioFocus ??
      (_useProcessAudioFocus
          ? AudioFocusCoordinator.ensureProcessActive()
          : null);

  void _ensureAudioFocusRegistered() {
    if (_audioFocusRegistered || _disposed) return;
    final callbacks = AudioFocusClientCallbacks(
      pause: _pauseForAudioFocus,
      resume: _resumeForAudioFocus,
      isPlaying: () => __player?.state.playing ?? false,
    );
    final explicit = _audioFocus;
    if (explicit != null) {
      _unregisterAudioFocus = explicit.registerLesson(this, callbacks);
      _audioFocusRegistered = true;
    } else if (_useProcessAudioFocus) {
      _unregisterAudioFocus = AudioFocusCoordinator.registerProcessLesson(
        this,
        callbacks,
      );
      _audioFocusRegistered = true;
    }
  }

  Future<void> _pauseForAudioFocus() async {
    final player = __player;
    if (_disposed || player == null || !player.state.playing) return;
    await player.pause();
  }

  Future<void> _resumeForAudioFocus() async {
    if (_disposed || __player == null) return;
    final opGen = _openGen;
    if (!await _notifyLessonPlay() || _disposed || opGen != _openGen) return;
    await _runWithLessonFocusRollback(opGen, () => __player!.play());
  }

  Future<bool> _notifyLessonPlay() async {
    _ensureAudioFocusRegistered();
    final focus = _activeAudioFocus;
    if (focus == null) return true;
    return await focus.beginLesson(this) &&
        !_disposed &&
        focus.isPlaybackActive(this);
  }

  Future<bool> _verifyOpenFocus(int openGen) async {
    if (_disposed || openGen != _openGen) return false;
    final focus = _activeAudioFocus;
    if (focus == null || focus.isPlaybackActive(this)) return true;
    await _player.stop();
    focus.releaseLesson(this);
    return false;
  }

  Future<void> _runWithLessonFocusRollback(
    int expectedGen,
    Future<void> Function() body,
  ) async {
    try {
      await body();
    } on Object {
      final notPlaying = !(__player?.state.playing ?? false);
      if (!_disposed && expectedGen == _openGen && notPlaying) {
        _notifyLessonInactive();
      }
      rethrow;
    }
  }

  void _notifyLessonInactive() => _activeAudioFocus?.releaseLesson(this);

  mk.Player get _player {
    final existing = __player;
    if (existing != null) return existing;
    if (_disposed) {
      throw StateError('MediaKitPlayerEngine has been disposed');
    }
    _ensureInitialized();
    final created = _playerFactory();
    __player = created;
    _attachPlayerStreams(created);
    return created;
  }

  void _attachPlayerStreams(mk.Player player) {
    if (_disposed) return;
    unawaited(_cancelPlayerStreamSubscriptions());
    _playerStreamSubs.addAll([
      _forwardStream(player.stream.position, _positionController),
      _forwardStream(player.stream.duration, _durationController),
      _forwardStream(player.stream.playing, _playingController),
      _forwardStream(player.stream.buffering, _bufferingController),
      _forwardStream<void>(
        player.stream.completed.where((ended) => ended).map((_) {
          _notifyLessonInactive();
        }),
        _completedController,
      ),
    ]);
  }

  StreamSubscription<T> _forwardStream<T>(
    Stream<T> source,
    StreamController<T> target,
  ) {
    return source.listen(
      (event) {
        if (!target.isClosed) target.add(event);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!target.isClosed) target.addError(error, stackTrace);
      },
      onDone: () {
        if (!target.isClosed) unawaited(target.close());
      },
    );
  }

  Future<void> _cancelPlayerStreamSubscriptions() {
    if (_playerStreamSubs.isEmpty) return Future<void>.value();
    final subs = List<StreamSubscription<Object?>>.of(_playerStreamSubs);
    _playerStreamSubs.clear();
    return Future.wait(subs.map((sub) => sub.cancel()));
  }

  mk.Player get player => _player;

  /// Handle for the currently-held macOS security-scoped resource grant, if
  /// any. Owned by this engine and paired with [releaseBookmark] before the
  /// next `open()` or on `dispose()`. See ADR-0060.
  int? _scopeToken;

  VideoController? _videoController;

  /// Returns true when Mesa software GL has been requested via environment
  /// (including the Linux runner's startup hook for the `webview_software_gl`
  /// marker file).
  @visibleForTesting
  static bool isSoftwareGlEnvironment(Map<String, String> environment) {
    final raw = environment['LIBGL_ALWAYS_SOFTWARE']?.trim().toLowerCase();
    if (raw == null || raw.isEmpty) return false;
    return raw != '0' && raw != 'false' && raw != 'no';
  }

  /// Resolves the [VideoControllerConfiguration] for the target platform.
  ///
  /// Desktop defaults to hardware acceleration with uncapped framebuffer size
  /// so native textures track the video's resolution instead of downscaling or
  /// over-allocating a fixed 1920x1080 surface. Software rendering remains
  /// available explicitly or when Linux software GL is active.
  @visibleForTesting
  static VideoControllerConfiguration videoControllerConfigurationFor({
    required bool isAndroid,
    required bool isIOS,
    required bool isLinux,
    required Map<String, String> environment,
    bool? enableHardwareAccelerationOverride,
  }) {
    if (isAndroid || isIOS) {
      return const VideoControllerConfiguration();
    }
    final useHwAccel =
        enableHardwareAccelerationOverride ??
        !(isLinux && isSoftwareGlEnvironment(environment));
    return VideoControllerConfiguration(
      hwdec: 'auto-safe',
      enableHardwareAcceleration: useHwAccel,
    );
  }

  VideoControllerConfiguration get _videoControllerConfiguration =>
      videoControllerConfigurationFor(
        isAndroid: Platform.isAndroid,
        isIOS: Platform.isIOS,
        isLinux: Platform.isLinux,
        environment: Platform.environment,
        enableHardwareAccelerationOverride: _enableHardwareAccelerationOverride,
      );

  @visibleForTesting
  VideoControllerConfiguration get debugVideoControllerConfiguration =>
      _videoControllerConfiguration;

  VideoController get videoController {
    final existing = _videoController;
    if (existing != null) return existing;
    final created = VideoController(
      _player,
      configuration: _videoControllerConfiguration,
    );
    _videoController = created;
    return created;
  }

  @visibleForTesting
  void noteVideoControllerAttachedForTest() =>
      stageAttachHandle.markControllerAttached();

  Future<void> awaitMountedStageVideoController({
    Duration timeout = kVideoControllerAttachTimeout,
  }) {
    if (_videoController != null) return Future<void>.value();
    return stageAttachHandle.awaitAttached(timeout: timeout);
  }

  @override
  Stream<Duration> get position => _positionController.stream;

  /// [_player.stream.duration] is a broadcast stream that does not replay.
  /// [PlayerController] subscribes after `open` + other awaits, so the first
  /// duration event can be missed on Android. Seed from [_player.state.duration].
  @override
  Stream<Duration> get duration => Stream<Duration>.multi((controller) {
    final current = __player?.state.duration;
    if (current != null && current > Duration.zero) {
      controller.add(current);
    }
    final sub = _durationController.stream.listen(
      controller.add,
      onError: controller.addError,
      onDone: controller.close,
    );
    controller.onCancel = sub.cancel;
  }, isBroadcast: true);

  @override
  Stream<bool> get playing => _playingController.stream;

  @override
  Stream<bool> get buffering => _bufferingController.stream;

  @override
  Stream<void> get completed => _completedController.stream;

  @override
  Stream<mk.Tracks>? get mkTracksStream => __player?.stream.tracks;

  @override
  bool get supportsVideoPosterCapture => true;

  @override
  bool get supportsSubtitleDisabling => true;

  @override
  Future<void> awaitSurfaceReady() async {}

  @override
  Future<void> awaitSurfaceDetached() async {}

  @override
  void prepareNativeBackend() => stageAttachHandle.prepareNativeBackend();

  /// No metadata capability: MediaKit renders decoded frames directly, so
  /// there is no loading poster, no source identity, and no init timing.
  @override
  PlayerEngineMetadata? get metadata => null;

  @override
  void resetCompletionFlag() {}

  @override
  Future<void> teardownAfterClear({required bool keepSurfaceMounted}) => stop();

  @override
  ({bool playing, bool buffering}) get transportSnapshot {
    final player = __player;
    if (player == null) {
      return (playing: false, buffering: false);
    }
    return (playing: player.state.playing, buffering: player.state.buffering);
  }

  @override
  bool get keepSurfaceWhenParked => false;

  @override
  Future<void> open(PlayableSource source) async {
    final uri = switch (source) {
      LocalFilePlayableSource(:final uri) => uri,
      RemoteUrlPlayableSource(:final uri) => uri,
      YoutubePlayableSource() => throw UnsupportedError(
        'MediaKitPlayerEngine cannot open YouTube',
      ),
    };
    final incomingToken = switch (source) {
      LocalFilePlayableSource(:final scopeToken) => scopeToken,
      RemoteUrlPlayableSource() => null,
      YoutubePlayableSource() => null,
    };
    if (_disposed) {
      if (incomingToken != null) {
        await SecurityScopedBookmarkChannel.releaseBookmark(incomingToken);
      }
      return;
    }
    final openGen = ++_openGen;
    final previousToken = _scopeToken;
    _scopeToken = incomingToken;
    if (previousToken != null && previousToken != incomingToken) {
      await SecurityScopedBookmarkChannel.releaseBookmark(previousToken);
    }
    if (_disposed || openGen != _openGen) return;
    await awaitMountedStageVideoController();
    if (_disposed || openGen != _openGen) return;
    final focus = _activeAudioFocus;
    if (focus == null) {
      await _player.open(mk.Media(uri));
      return;
    }
    if (!await _notifyLessonPlay() || _disposed || openGen != _openGen) return;
    await _runWithLessonFocusRollback(openGen, () async {
      await _player.open(mk.Media(uri), play: false);
      if (!await _verifyOpenFocus(openGen)) return;
      await _player.play();
      await _verifyOpenFocus(openGen);
    });
  }

  @override
  Future<void> disableRenderedSubtitles() async {
    if (!_disposed) await _player.setSubtitleTrack(mk.SubtitleTrack.no());
  }

  @override
  Future<void> seek(Duration target) async {
    if (!_disposed) await _player.seek(target);
  }

  @override
  Future<void> setRate(double rate) async {
    if (!_disposed) await _player.setRate(rate);
  }

  @override
  Future<void> setVolumeNormalized(double volume) async {
    if (!_disposed) await _player.setVolume(volume.clamp(0, 1) * kVolumeScale);
  }

  @override
  Future<void> playOrPause() async {
    if (_disposed) return;
    final opGen = _openGen;
    if (__player?.state.playing ?? false) {
      _notifyLessonInactive();
      await _player.playOrPause();
      return;
    }
    if (!await _notifyLessonPlay() || _disposed || opGen != _openGen) return;
    await _runWithLessonFocusRollback(opGen, () => _player.playOrPause());
  }

  @override
  Future<void> play() async {
    if (_disposed) return;
    final opGen = _openGen;
    if (!await _notifyLessonPlay() || _disposed || opGen != _openGen) return;
    await _runWithLessonFocusRollback(opGen, () => _player.play());
  }

  @override
  Future<void> pause() async {
    if (_disposed) return;
    _notifyLessonInactive();
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;
    _notifyLessonInactive();
    await _player.stop();
  }

  @override
  Future<Uint8List?> screenshot({String? format}) async =>
      _disposed ? null : _player.screenshot(format: format);

  @override
  void warmVideoSurface() {}

  @override
  Future<void> dispose() => _disposeFuture ??= _disposeImpl();

  Future<void> _disposeImpl() async {
    _disposed = true;
    _openGen++;
    _unregisterAudioFocus?.call();
    _unregisterAudioFocus = null;
    _audioFocusRegistered = false;
    stageAttachHandle.dispose();
    final cancelFuture = _cancelPlayerStreamSubscriptions();
    final closeFutures = <Future<void>>[
      if (!_positionController.isClosed) _positionController.close(),
      if (!_durationController.isClosed) _durationController.close(),
      if (!_playingController.isClosed) _playingController.close(),
      if (!_bufferingController.isClosed) _bufferingController.close(),
      if (!_completedController.isClosed) _completedController.close(),
    ];
    try {
      final token = _scopeToken;
      if (token != null) {
        _scopeToken = null;
        await SecurityScopedBookmarkChannel.releaseBookmark(token);
      }
      final player = __player;
      __player = null;
      _videoController = null;
      await player?.dispose();
    } finally {
      await Future.wait([cancelFuture, ...closeFutures]);
    }
  }
}
