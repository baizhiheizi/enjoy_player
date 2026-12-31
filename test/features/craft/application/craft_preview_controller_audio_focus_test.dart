import 'dart:io';

import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fakes/fakes.dart';

void main() {
  test(
    'CraftPreviewController cold start bootstraps focus so capture pauses it',
    () async {
      final session = FakeAudioSessionAdapter(closeOnDispose: true);
      AudioFocusCoordinator.setDefaultSessionAdapterFactoryForTesting(
        () => session,
      );
      addTearDown(() async {
        await AudioFocusCoordinator.resetProcessActiveForTesting();
        AudioFocusCoordinator.setDefaultSessionAdapterFactoryForTesting(null);
      });

      final tmp = await Directory.systemTemp.createTemp('craft_focus_test_');
      final file = File('${tmp.path}/card.mp3')..writeAsBytesSync([1, 2, 3]);
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      final fakePlayer = FakeMkPlayer();
      final controller = CraftPreviewController(
        ensureInitialized: () {},
        playerFactory: () => fakePlayer,
      );
      addTearDown(controller.dispose);

      expect(AudioFocusCoordinator.processActive, isNull);
      await controller.playFile(file.path);
      expect(AudioFocusCoordinator.processActive, isNotNull);
      expect(session.events, ['configurePlayback', 'setActive(true)']);

      await AudioFocusCoordinator.processActive!.beginCapture(Object());
      expect(fakePlayer.pauseCalls, 1);
    },
  );
}
