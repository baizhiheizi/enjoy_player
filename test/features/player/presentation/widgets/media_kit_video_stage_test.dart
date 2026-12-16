import 'dart:async';

import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';
import 'package:enjoy_player/features/player/presentation/widgets/media_kit_video_stage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart'
    show PlatformVideoController, Video, VideoController;

class _TestMediaKitEngine extends MediaKitPlayerEngine {
  _TestMediaKitEngine(this._controller);

  final VideoController _controller;

  @override
  VideoController get videoController => _controller;
}

class _FakeVideoController implements VideoController {
  _FakeVideoController(this.player);

  @override
  final ValueNotifier<int?> id = ValueNotifier<int?>(null);

  @override
  final ValueNotifier<Rect?> rect = ValueNotifier<Rect?>(null);

  @override
  final ValueNotifier<PlatformVideoController?> notifier =
      ValueNotifier<PlatformVideoController?>(null);

  @override
  final mk.Player player;

  final Completer<void> firstFrame = Completer<void>();

  @override
  Future<void> get waitUntilFirstFrameRendered => firstFrame.future;

  void disposeNotifiers() {
    id.dispose();
    rect.dispose();
    notifier.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePlayer implements mk.Player {
  final StreamController<int?> widthController =
      StreamController<int?>.broadcast();
  final StreamController<int?> heightController =
      StreamController<int?>.broadcast();

  @override
  mk.PlayerState state = const mk.PlayerState();

  @override
  late final mk.PlayerStream stream = mk.PlayerStream(
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    widthController.stream,
    heightController.stream,
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
  );

  void emitDimensions(int? width, int? height) {
    state = state.copyWith(width: width, height: height);
    widthController.add(width);
    heightController.add(height);
  }

  Future<void> closeControllers() async {
    await widthController.close();
    await heightController.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'MediaKitVideoStage waits for non-zero video dimensions before pulsing and re-arms on reset',
    (tester) async {
      final player = _FakePlayer();
      final controller = _FakeVideoController(player);
      final engine = _TestMediaKitEngine(controller)..prepareNativeBackend();
      addTearDown(() async {
        controller.disposeNotifiers();
        await player.closeControllers();
        await engine.dispose();
      });

      controller.id.value = 1;
      controller.rect.value = const Rect.fromLTWH(0, 0, 1920, 1080);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaKitVideoStage(
              engine: engine,
              maxWidth: 320,
              maxHeight: 180,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      var video = tester.widget<Video>(find.byType(Video));
      expect(video.width, 320);
      expect(video.height, 180);

      player.emitDimensions(1280, 720);
      await Future<void>.microtask(() {});
      await tester.pump();
      await tester.pump();

      video = tester.widget<Video>(find.byType(Video));
      expect(video.width, 320 - kVideoTextureKickInset);
      expect(video.height, 180 - kVideoTextureKickInset);

      await tester.pump();
      video = tester.widget<Video>(find.byType(Video));
      expect(video.width, 320);
      expect(video.height, 180);

      player.emitDimensions(null, null);
      await Future<void>.microtask(() {});
      await tester.pump();
      player.emitDimensions(1920, 1080);
      await Future<void>.microtask(() {});
      await tester.pump();
      await tester.pump();

      video = tester.widget<Video>(find.byType(Video));
      expect(video.width, 320 - kVideoTextureKickInset);
      expect(video.height, 180 - kVideoTextureKickInset);

      await tester.pump();
      video = tester.widget<Video>(find.byType(Video));
      expect(video.width, 320);
      expect(video.height, 180);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MediaKitVideoStage does not latch kick when dimensions reset before post-frame callback',
    (tester) async {
      final player = _FakePlayer();
      final controller = _FakeVideoController(player);
      final engine = _TestMediaKitEngine(controller)..prepareNativeBackend();
      addTearDown(() async {
        controller.disposeNotifiers();
        await player.closeControllers();
        await engine.dispose();
      });

      controller.id.value = 1;
      controller.rect.value = const Rect.fromLTWH(0, 0, 1920, 1080);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaKitVideoStage(
              engine: engine,
              maxWidth: 320,
              maxHeight: 180,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      player.emitDimensions(1280, 720);
      await Future<void>.microtask(() {});
      player.emitDimensions(null, null);
      await Future<void>.microtask(() {});

      for (var i = 0; i < 3; i++) {
        await tester.pump();
        final video = tester.widget<Video>(find.byType(Video));
        expect(video.width, 320);
        expect(video.height, 180);
      }

      player.emitDimensions(1920, 1080);
      await Future<void>.microtask(() {});
      await tester.pump();
      await tester.pump();

      var video = tester.widget<Video>(find.byType(Video));
      expect(video.width, 320 - kVideoTextureKickInset);
      expect(video.height, 180 - kVideoTextureKickInset);

      await tester.pump();
      video = tester.widget<Video>(find.byType(Video));
      expect(video.width, 320);
      expect(video.height, 180);
      expect(tester.takeException(), isNull);
    },
  );
}
