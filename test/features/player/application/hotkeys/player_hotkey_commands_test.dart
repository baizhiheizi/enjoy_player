import 'package:enjoy_player/core/window/window_fullscreen_provider.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkey_command.dart';
import 'package:enjoy_player/features/player/application/hotkeys/player_hotkey_commands.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../fakes/fakes.dart';

PlaybackSession _session({required String mediaType}) => PlaybackSession(
  mediaId: 'm1',
  dexieTargetType: mediaType == 'video' ? 'Video' : 'Audio',
  mediaType: mediaType,
  mediaTitle: 'Test',
  durationSeconds: 60,
  currentTimeSeconds: 0,
  currentSegmentIndex: 0,
  language: 'en',
  startedAt: DateTime(2026),
  lastActiveAt: DateTime(2026),
);

void main() {
  late FakePlayerController player;
  late FakeWindowFullscreen fullscreen;
  late FakePlayerInteractions interactions;
  late ProviderContainer container;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    player = FakePlayerController();
    fullscreen = FakeWindowFullscreen(fullscreen: false);
    container = ProviderContainer(
      overrides: [
        playerControllerProvider.overrideWith(() => player),
        windowFullscreenProvider.overrideWith(() => fullscreen),
        playerInteractionsProvider.overrideWith(
          (ref) => interactions = FakePlayerInteractions(ref),
        ),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    container.read(playerInteractionsProvider);
  });

  HotkeyCtx ctx() => HotkeyCtx(read: container.read, listenerContext: null);

  group('registry', () {
    test('keeps the old session-block chain order', () {
      expect(playerHotkeyCommands.map((c) => c.actionId).toList(), [
        'player.togglePlay',
        'player.toggleExpand',
        'player.toggleFullscreen',
        'player.prevLine',
        'player.nextLine',
        'player.replayLine',
        'player.toggleEchoMode',
        'player.toggleBlurPractice',
        'player.slowDown',
        'player.speedUp',
        'player.expandEchoBackward',
        'player.expandEchoForward',
        'player.shrinkEchoBackward',
        'player.shrinkEchoForward',
      ]);
    });
  });

  group('player.togglePlay', () {
    test('with a live session, toggles playback', () {
      player.setSessionOverride(_session(mediaType: 'video'));
      const TogglePlayHotkeyCommand().execute(ctx());
      expect(player.togglePlayCalls(), 1);
    });

    test('without a session, canExecute is false', () {
      expect(const TogglePlayHotkeyCommand().canExecute(ctx()), isFalse);
    });
  });

  group('player.toggleExpand', () {
    test('without a session, canExecute is false', () {
      expect(const ToggleExpandHotkeyCommand().canExecute(ctx()), isFalse);
    });
  });

  group('player.toggleFullscreen', () {
    test('video session on desktop toggles fullscreen', () {
      player.setSessionOverride(_session(mediaType: 'video'));
      expect(const ToggleFullscreenHotkeyCommand().canExecute(ctx()), isTrue);
      const ToggleFullscreenHotkeyCommand().execute(ctx());
      expect(fullscreen.toggleCalls(), 1);
    });

    test('audio session does not toggle', () {
      player.setSessionOverride(_session(mediaType: 'audio'));
      expect(const ToggleFullscreenHotkeyCommand().canExecute(ctx()), isFalse);
    });

    test('non-desktop does not toggle', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      player.setSessionOverride(_session(mediaType: 'video'));
      expect(const ToggleFullscreenHotkeyCommand().canExecute(ctx()), isFalse);
    });

    test('without a session, canExecute is false', () {
      expect(const ToggleFullscreenHotkeyCommand().canExecute(ctx()), isFalse);
    });
  });

  group('player interactions commands', () {
    void expectInvoked(HotkeyCommand command, int Function() calls) {
      player.setSessionOverride(_session(mediaType: 'video'));
      command.execute(ctx());
      expect(calls(), 1);
    }

    test('prevLine', () {
      expectInvoked(
        playerHotkeyCommands
            .where((c) => c.actionId == 'player.prevLine')
            .first,
        () => interactions.prevLineCalls,
      );
    });

    test('nextLine', () {
      expectInvoked(
        playerHotkeyCommands
            .where((c) => c.actionId == 'player.nextLine')
            .first,
        () => interactions.nextLineCalls,
      );
    });

    test('replayLine', () {
      expectInvoked(
        playerHotkeyCommands
            .where((c) => c.actionId == 'player.replayLine')
            .first,
        () => interactions.replayLineCalls,
      );
    });

    test('toggleEchoMode', () {
      expectInvoked(
        playerHotkeyCommands
            .where((c) => c.actionId == 'player.toggleEchoMode')
            .first,
        () => interactions.toggleEchoCalls,
      );
    });

    test('toggleBlurPractice', () {
      expectInvoked(
        playerHotkeyCommands
            .where((c) => c.actionId == 'player.toggleBlurPractice')
            .first,
        () => interactions.toggleBlurCalls,
      );
    });

    test('expandEchoBackward', () {
      expectInvoked(
        playerHotkeyCommands
            .where((c) => c.actionId == 'player.expandEchoBackward')
            .first,
        () => interactions.expandEchoBackwardCalls,
      );
    });

    test('expandEchoForward', () {
      expectInvoked(
        playerHotkeyCommands
            .where((c) => c.actionId == 'player.expandEchoForward')
            .first,
        () => interactions.expandEchoForwardCalls,
      );
    });

    test('shrinkEchoBackward', () {
      expectInvoked(
        playerHotkeyCommands
            .where((c) => c.actionId == 'player.shrinkEchoBackward')
            .first,
        () => interactions.shrinkEchoBackwardCalls,
      );
    });

    test('shrinkEchoForward', () {
      expectInvoked(
        playerHotkeyCommands
            .where((c) => c.actionId == 'player.shrinkEchoForward')
            .first,
        () => interactions.shrinkEchoForwardCalls,
      );
    });

    test('line hotkeys without a session are gated off', () {
      for (final command in playerHotkeyCommands) {
        expect(command.canExecute(ctx()), isFalse, reason: command.actionId);
      }
    });
  });
}
