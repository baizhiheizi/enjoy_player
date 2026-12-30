/// Declarative open for a route param [mediaId] / [PlayerLaunchRequest].
library;

import 'package:cross_file/cross_file.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/riverpod/app_retry_policy.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/open_media_options.dart';
import 'package:enjoy_player/features/player/domain/player_launch_request.dart';

/// Default open (restore last position / echo) for simple `/player/:id` routes.
final openMediaActionProvider = FutureProvider.autoDispose.family<void, String>(
  (ref, mediaId) async {
    await ref.watch(
      openMediaLaunchProvider(PlayerLaunchRequest(mediaId: mediaId)).future,
    );
  },
  retry: noProviderRetry,
);

/// Full launch pipeline: open → readiness → optional seek/clip → autoplay.
final openMediaLaunchProvider = FutureProvider.autoDispose
    .family<void, PlayerLaunchRequest>((ref, request) async {
      await Future<void>.delayed(Duration.zero);

      final player = ref.read(playerControllerProvider.notifier);
      final echo = ref.read(echoModeProvider.notifier);

      if (request.isExplicitLaunch) {
        echo.deactivate();
        await player.openMedia(
          request.mediaId,
          options: OpenMediaOptions.explicitLaunch,
        );
      } else {
        await player.openMedia(request.mediaId);
      }

      final gen = player.openGeneration;

      await player.activeEngine.awaitSurfaceReady();
      if (player.isOpenStale(gen)) return;

      final start = request.startSec;
      if (start != null) {
        await player.seekToSeconds(start);
        if (player.isOpenStale(gen)) return;
      }

      final end = request.endSec;
      if (request.activateClipWindow && start != null && end != null) {
        echo.activateClipWindow(startSeconds: start, endSeconds: end);
      }

      if (request.autoplay) {
        if (player.isOpenStale(gen)) return;
        await player.play();
      }
    }, retry: noProviderRetry);

/// Relocates a local file, re-opens [mediaId], and invalidates launch providers.
///
/// Takes the root [ProviderContainer] so relocation and invalidation finish
/// cleanly even if the calling route unmounts while relocation is pending.
Future<void> relocateAndOpenMedia(
  ProviderContainer container,
  String mediaId,
  XFile picked,
) async {
  final lib = container.read(mediaLibraryRepositoryProvider);
  final player = container.read(playerControllerProvider.notifier);
  await lib.relocateLocalFile(mediaId: mediaId, picked: picked);
  player.publishSession(null);
  await player.openMedia(mediaId);
  container.invalidate(openMediaActionProvider(mediaId));
  container.invalidate(
    openMediaLaunchProvider(PlayerLaunchRequest(mediaId: mediaId)),
  );
}
