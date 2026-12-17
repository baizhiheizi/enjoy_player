/// Dart side of the Linux D-Bus desktop bridge (ScreenSaver inhibit + MPRIS2).
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/application/player_state_providers.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';

final _log = logNamed('linux.desktop');

const String kLinuxDesktopChannelName = 'enjoy_player/linux_desktop';

/// Snapshot published over `org.mpris.MediaPlayer2.Player`.
@immutable
class LinuxMprisMetadata {
  const LinuxMprisMetadata({
    required this.status,
    required this.title,
    required this.mediaId,
    required this.durationUs,
    this.artUrl,
    required this.canNavigate,
  });

  static const stopped = LinuxMprisMetadata(
    status: 'Stopped',
    title: '',
    mediaId: '',
    durationUs: 0,
    canNavigate: false,
  );

  final String status;
  final String title;
  final String mediaId;
  final int durationUs;
  final String? artUrl;
  final bool canNavigate;

  Map<String, Object?> toMethodArgs() => <String, Object?>{
    'status': status,
    'title': title,
    'mediaId': mediaId,
    'durationUs': durationUs,
    'artUrl': artUrl,
    'canNavigate': canNavigate,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LinuxMprisMetadata &&
          status == other.status &&
          title == other.title &&
          mediaId == other.mediaId &&
          durationUs == other.durationUs &&
          artUrl == other.artUrl &&
          canNavigate == other.canNavigate;

  @override
  int get hashCode =>
      Object.hash(status, title, mediaId, durationUs, artUrl, canNavigate);
}

/// Whether active playback should inhibit the desktop screensaver and idle lock.
bool shouldInhibitScreenSaver({
  required bool isPlaying,
  required PlaybackChrome? chrome,
}) => isPlaying && chrome != null && chrome.mediaType == 'video';

/// Maps playback state and chrome metadata into an MPRIS2 snapshot.
LinuxMprisMetadata buildMprisMetadata({
  required bool isPlaying,
  required PlaybackChrome? chrome,
}) {
  if (chrome == null) {
    return LinuxMprisMetadata.stopped;
  }
  final durationUs = chrome.durationSeconds > 0
      ? (chrome.durationSeconds * 1000000).round()
      : 0;
  return LinuxMprisMetadata(
    status: isPlaying ? 'Playing' : 'Paused',
    title: chrome.mediaTitle,
    mediaId: chrome.mediaId,
    durationUs: durationUs,
    artUrl: chrome.thumbnailUrl,
    canNavigate: true,
  );
}

/// Communicates with the native Linux runner for idle inhibition and MPRIS2.
class LinuxDesktopBridge {
  LinuxDesktopBridge({MethodChannel? channel, this.isLinuxOverride})
    : _channel = channel ?? const MethodChannel(kLinuxDesktopChannelName);

  final MethodChannel _channel;
  final bool? isLinuxOverride;

  bool? _lastInhibit;
  LinuxMprisMetadata? _lastMpris;
  Future<void> Function(String command)? _mprisHandler;
  bool _channelHandlerBound = false;

  bool get _isLinux => isLinuxOverride ?? Platform.isLinux;

  Future<void> setIdleInhibit({
    required bool inhibit,
    required String reason,
  }) async {
    if (!_isLinux) return;
    if (_lastInhibit == inhibit) return;
    _lastInhibit = inhibit;
    try {
      await _channel.invokeMethod<void>('setIdleInhibit', <String, Object?>{
        'inhibit': inhibit,
        'reason': reason,
      });
    } on MissingPluginException {
      _log.fine('linux desktop bridge unavailable for setIdleInhibit');
    } on PlatformException catch (e, st) {
      _log.warning('setIdleInhibit failed', e, st);
    }
  }

  Future<void> updateMpris(LinuxMprisMetadata snapshot) async {
    if (!_isLinux) return;
    if (_lastMpris == snapshot) return;
    _lastMpris = snapshot;
    try {
      await _channel.invokeMethod<void>('updateMpris', snapshot.toMethodArgs());
    } on MissingPluginException {
      _log.fine('linux desktop bridge unavailable for updateMpris');
    } on PlatformException catch (e, st) {
      _log.warning('updateMpris failed', e, st);
    }
  }

  void setMprisCommandHandler(Future<void> Function(String command)? handler) {
    _mprisHandler = handler;
    if (!_isLinux) return;
    if (handler != null && !_channelHandlerBound) {
      _channel.setMethodCallHandler(_onMethodCall);
      _channelHandlerBound = true;
    } else if (handler == null && _channelHandlerBound) {
      _channel.setMethodCallHandler(null);
      _channelHandlerBound = false;
    }
  }

  Future<Object?> _onMethodCall(MethodCall call) async {
    if (call.method != 'mprisCommand') return null;
    final command = call.arguments;
    if (command is! String) return null;
    final handler = _mprisHandler;
    if (handler != null) {
      await handler(command);
    }
    return null;
  }
}

final linuxDesktopBridgeProvider = Provider<LinuxDesktopBridge>(
  (ref) => LinuxDesktopBridge(),
);

final linuxDesktopIntegrationProvider = Provider<void>((ref) {
  if (!Platform.isLinux || Platform.environment.containsKey('FLUTTER_TEST')) {
    return;
  }

  final bridge = ref.watch(linuxDesktopBridgeProvider);

  bridge.setMprisCommandHandler((command) async {
    if (ref.read(playerControllerProvider) == null) return;
    final ctrl = ref.read(playerControllerProvider.notifier);
    switch (command) {
      case 'play':
        await ctrl.play();
      case 'pause':
      case 'stop':
        await ctrl.activeEngine.pause();
      case 'playPause':
        await ctrl.togglePlay();
      case 'next':
        await ref.read(playerInteractionsProvider).nextLine();
      case 'previous':
        await ref.read(playerInteractionsProvider).prevLine();
    }
  });

  ref.onDispose(() {
    bridge.setMprisCommandHandler(null);
    unawaited(
      bridge.setIdleInhibit(inhibit: false, reason: 'Enjoy Player closed'),
    );
  });

  final isPlaying = ref.watch(playerIsPlayingProvider).valueOrNull ?? false;
  final chrome = ref.watch(playerControllerProvider.select(playbackChromeOf));

  final inhibit = shouldInhibitScreenSaver(
    isPlaying: isPlaying,
    chrome: chrome,
  );
  final reason = chrome != null && chrome.mediaTitle.isNotEmpty
      ? 'Playing ${chrome.mediaTitle}'
      : 'Playing video';

  unawaited(bridge.setIdleInhibit(inhibit: inhibit, reason: reason));
  unawaited(
    bridge.updateMpris(
      buildMprisMetadata(isPlaying: isPlaying, chrome: chrome),
    ),
  );
});
