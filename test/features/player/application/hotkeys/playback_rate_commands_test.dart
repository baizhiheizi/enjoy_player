import 'package:enjoy_player/features/hotkeys/application/hotkey_command.dart';
import 'package:enjoy_player/features/player/application/hotkeys/playback_rate_commands.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/domain/transport_decisions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../fakes/fakes.dart';

PlaybackSession _videoSession() => PlaybackSession(
  mediaId: 'm1',
  dexieTargetType: 'Video',
  mediaType: 'video',
  mediaTitle: 'Test',
  durationSeconds: 60,
  currentTimeSeconds: 0,
  currentSegmentIndex: 0,
  language: 'en',
  startedAt: DateTime(2026),
  lastActiveAt: DateTime(2026),
);

void main() {
  ({ProviderContainer container, FakePlayerPreferencesCtrl prefs}) harness({
    PlaybackSession? session,
    double rate = 1.0,
  }) {
    final prefs = FakePlayerPreferencesCtrl(initialRate: rate);
    final player = FakePlayerController(sessionOverride: session);
    final container = ProviderContainer(
      overrides: [
        playerControllerProvider.overrideWith(() => player),
        playerPreferencesCtrlProvider.overrideWith(() => prefs),
      ],
    );
    addTearDown(container.dispose);
    return (container: container, prefs: prefs);
  }

  HotkeyCtx ctxFor(ProviderContainer container) =>
      HotkeyCtx(read: container.read, listenerContext: null);

  group('registry', () {
    test('exposes slowDown then speedUp in dispatch order', () {
      expect(playbackRateHotkeyCommands.map((c) => c.actionId).toList(), [
        'player.slowDown',
        'player.speedUp',
      ]);
    });

    test('nudges map to the D10 directions', () {
      expect(
        (playbackRateHotkeyCommands.first as PlaybackRateHotkeyCommand)
            .direction,
        PlaybackRateDirection.slower,
      );
      expect(
        (playbackRateHotkeyCommands.last as PlaybackRateHotkeyCommand)
            .direction,
        PlaybackRateDirection.faster,
      );
    });
  });

  group('player.slowDown', () {
    test('with a live session, applies one 0.05 step down', () {
      final h = harness(session: _videoSession(), rate: 1.0);
      const PlaybackRateHotkeyCommand(
        actionId: 'player.slowDown',
        direction: PlaybackRateDirection.slower,
      ).execute(ctxFor(h.container));
      expect(h.prefs.setPlaybackRateCalls, [0.95]);
    });

    test('at the floor, still applies the clamped 0.25 rate', () {
      final h = harness(session: _videoSession(), rate: 0.25);
      const PlaybackRateHotkeyCommand(
        actionId: 'player.slowDown',
        direction: PlaybackRateDirection.slower,
      ).execute(ctxFor(h.container));
      expect(h.prefs.setPlaybackRateCalls, [0.25]);
    });

    test('without a session, canExecute is false', () {
      final h = harness();
      const command = PlaybackRateHotkeyCommand(
        actionId: 'player.slowDown',
        direction: PlaybackRateDirection.slower,
      );
      expect(command.canExecute(ctxFor(h.container)), isFalse);
    });
  });

  group('player.speedUp', () {
    test('with a live session, applies one 0.05 step up', () {
      final h = harness(session: _videoSession(), rate: 1.0);
      const PlaybackRateHotkeyCommand(
        actionId: 'player.speedUp',
        direction: PlaybackRateDirection.faster,
      ).execute(ctxFor(h.container));
      expect(h.prefs.setPlaybackRateCalls, [1.05]);
    });

    test('at the ceiling, still applies the clamped 2.0 rate', () {
      final h = harness(session: _videoSession(), rate: 2.0);
      const PlaybackRateHotkeyCommand(
        actionId: 'player.speedUp',
        direction: PlaybackRateDirection.faster,
      ).execute(ctxFor(h.container));
      expect(h.prefs.setPlaybackRateCalls, [2.0]);
    });

    test('without a session, canExecute is false', () {
      final h = harness();
      const command = PlaybackRateHotkeyCommand(
        actionId: 'player.speedUp',
        direction: PlaybackRateDirection.faster,
      );
      expect(command.canExecute(ctxFor(h.container)), isFalse);
    });
  });
}
