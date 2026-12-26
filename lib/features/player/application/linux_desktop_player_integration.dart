/// Player wiring for the Linux D-Bus desktop bridge (ScreenSaver + MPRIS2).
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/platform/linux_desktop_bridge.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/application/player_state_providers.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';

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
