import 'dart:async';
import 'dart:io' show Platform;

import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_player_engine.dart';
import 'package:enjoy_player/features/player/presentation/widgets/media_kit_video_stage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart'
    show PlatformVideoController, Video, VideoController;

/// Counts reads of [MediaKitPlayerEngine.videoController] and answers with a
/// stub instead of allocating a real controller — a real one spawns
/// media_kit's native machinery, which cannot run inside the FakeAsync
/// widget-test binding. The counter pins "nothing reads the controller while
/// the gate is closed" (the #658 stage-only rule), and the returned stub lets
/// the armed rebuild mount a real [Video] widget on top of the placeholder
/// branch.
class _GateProbeEngine extends MediaKitPlayerEngine {
  int videoControllerReads = 0;

  @override
  VideoController get videoController {
    videoControllerReads++;
    noteVideoControllerAttachedForTest();
    return _StubVideoController();
  }
}

/// Stub [VideoController]: `id`/`rect`/`notifier` stay null so [Video]
/// renders its placeholder; `player` answers only the members [Video]'s
/// state subscriptions touch. Every other member is unreachable in this
/// test and answered loudly by [noSuchMethod].
class _StubVideoController implements VideoController {
  @override
  final ValueNotifier<int?> id = ValueNotifier<int?>(null);

  @override
  final ValueNotifier<Rect?> rect = ValueNotifier<Rect?>(null);

  @override
  final ValueNotifier<PlatformVideoController?> notifier =
      ValueNotifier<PlatformVideoController?>(null);

  @override
  final mk.Player player = _StubPlayer();

  @override
  Future<void> get waitUntilFirstFrameRendered => Completer<void>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Stub [mk.Player] for [_StubVideoController]: real `state`/`stream` values
/// so [Video]'s initState subscriptions attach to completed streams instead
/// of touching native code.
class _StubPlayer implements mk.Player {
  @override
  final mk.PlayerState state = const mk.PlayerState();

  @override
  final mk.PlayerStream stream = const mk.PlayerStream(
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
    Stream.empty(),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('MediaKitPlayerEngine on Linux', () {
    test('can be instantiated on Linux without throwing', () {
      final engine = MediaKitPlayerEngine();
      expect(engine, isNotNull);
    });

    test(
      'desktop defaults to hardware acceleration with uncapped framebuffer',
      () {
        final config = MediaKitPlayerEngine.videoControllerConfigurationFor(
          isAndroid: false,
          isIOS: false,
          isLinux: true,
          environment: const {},
        );
        expect(config.enableHardwareAcceleration, isTrue);
        expect(config.hwdec, 'auto-safe');
        expect(config.width, isNull);
        expect(config.height, isNull);
      },
    );

    test('Linux software-GL environment falls back to software rendering', () {
      final swConfig = MediaKitPlayerEngine.videoControllerConfigurationFor(
        isAndroid: false,
        isIOS: false,
        isLinux: true,
        environment: const {'LIBGL_ALWAYS_SOFTWARE': '1'},
      );
      expect(swConfig.enableHardwareAcceleration, isFalse);
      expect(swConfig.width, isNull);
      expect(swConfig.height, isNull);

      final disabledFlagConfig =
          MediaKitPlayerEngine.videoControllerConfigurationFor(
            isAndroid: false,
            isIOS: false,
            isLinux: true,
            environment: const {'LIBGL_ALWAYS_SOFTWARE': '0'},
          );
      expect(disabledFlagConfig.enableHardwareAcceleration, isTrue);
    });

    test('explicit software fallback override disables hwaccel on desktop', () {
      final engine = MediaKitPlayerEngine(enableHardwareAcceleration: false);
      final config = engine.debugVideoControllerConfiguration;
      expect(config.enableHardwareAcceleration, isFalse);
      expect(config.width, isNull);
      expect(config.height, isNull);
    });

    test('mobile platforms return stock VideoControllerConfiguration', () {
      final android = MediaKitPlayerEngine.videoControllerConfigurationFor(
        isAndroid: true,
        isIOS: false,
        isLinux: false,
        environment: const {'LIBGL_ALWAYS_SOFTWARE': '1'},
      );
      final ios = MediaKitPlayerEngine.videoControllerConfigurationFor(
        isAndroid: false,
        isIOS: true,
        isLinux: false,
        environment: const {'LIBGL_ALWAYS_SOFTWARE': '1'},
      );
      expect(android.width, isNull);
      expect(android.height, isNull);
      expect(ios.width, isNull);
      expect(ios.height, isNull);
    });

    test('warmVideoSurface does not throw on Linux', () {
      final engine = MediaKitPlayerEngine();
      expect(() => engine.warmVideoSurface(), returnsNormally);
    }, skip: !Platform.isLinux);

    test(
      'supportsVideoPosterCapture is true on Linux (same as other desks)',
      () {
        final engine = MediaKitPlayerEngine();
        expect(
          engine.supportsVideoPosterCapture,
          true,
          reason: 'media_kit screenshot works on Linux (libmpv frame capture).',
        );
      },
    );

    test('nativeBackendAllowedListenable fires when prepareNativeBackend arms '
        'the gate (issue #751)', () {
      final engine = MediaKitPlayerEngine();
      var fired = 0;
      engine.nativeBackendAllowedListenable.addListener(() => fired++);

      expect(engine.nativeBackendAllowed, isFalse);
      expect(fired, 0);

      engine.prepareNativeBackend();
      expect(engine.nativeBackendAllowed, isTrue);
      expect(fired, 1, reason: 'one notification per arm');
    });

    test(
      'nativeBackendAllowedListenable observer alone does not stall awaitMountedStageVideoController',
      () async {
        final engine = MediaKitPlayerEngine()..prepareNativeBackend();
        engine.nativeBackendAllowedListenable.addListener(() {});
        await engine
            .awaitMountedStageVideoController(
              timeout: const Duration(seconds: 5),
            )
            .timeout(const Duration(milliseconds: 100));
        await engine.dispose();
      },
    );

    testWidgets(
      'native backend gate lives in the video stage only (issue #658)',
      (tester) async {
        final engine = _GateProbeEngine();

        Future<void> pumpStage() => tester.pumpWidget(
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

        expect(engine.nativeBackendAllowed, isFalse);
        await pumpStage();
        expect(find.byType(Video), findsNothing);
        expect(engine.videoControllerReads, 0);
        expect(tester.takeException(), isNull);

        engine.warmVideoSurface();
        expect(engine.nativeBackendAllowed, isFalse);
        await pumpStage();
        expect(find.byType(Video), findsNothing);
        expect(engine.videoControllerReads, 0);
        expect(tester.takeException(), isNull);

        engine.prepareNativeBackend();
        expect(engine.nativeBackendAllowed, isTrue);
        await tester.pump();
        expect(
          engine.videoControllerReads,
          1,
          reason: 'exactly one read: the armed branch building the stage',
        );
        expect(find.byType(Video), findsOneWidget);
        expect(tester.takeException(), isNull);

        await engine.dispose();
      },
    );

    testWidgets(
      'awaitMountedStageVideoController returns immediately when unmounted and waits for armed stage build',
      (tester) async {
        final unmounted = MediaKitPlayerEngine()..prepareNativeBackend();
        await unmounted.awaitMountedStageVideoController();
        await unmounted.dispose();

        final engine = _GateProbeEngine();
        final showStage = ValueNotifier<bool>(true);
        addTearDown(showStage.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ValueListenableBuilder<bool>(
                valueListenable: showStage,
                builder: (context, visible, _) {
                  if (!visible) return const SizedBox.shrink();
                  return MediaKitVideoStage(
                    engine: engine,
                    maxWidth: 320,
                    maxHeight: 180,
                  );
                },
              ),
            ),
          ),
        );

        await engine.awaitMountedStageVideoController();
        expect(engine.videoControllerReads, 0);

        engine.prepareNativeBackend();
        var completed = false;
        final wait = engine.awaitMountedStageVideoController().then(
          (_) => completed = true,
        );
        await Future<void>.microtask(() {});
        expect(completed, isFalse);

        await tester.pump();
        await wait;
        expect(completed, isTrue);
        expect(engine.videoControllerReads, 1);

        await engine.dispose();
      },
    );

    testWidgets(
      'awaitMountedStageVideoController unblocks when mounted stage unmounts before attach',
      (tester) async {
        final engine = _NoAttachGateEngine();
        final showStage = ValueNotifier<bool>(true);
        addTearDown(showStage.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ValueListenableBuilder<bool>(
                valueListenable: showStage,
                builder: (context, visible, _) {
                  if (!visible) return const SizedBox.shrink();
                  return MediaKitVideoStage(
                    engine: engine,
                    maxWidth: 320,
                    maxHeight: 180,
                  );
                },
              ),
            ),
          ),
        );

        engine.prepareNativeBackend();
        var completed = false;
        final wait = engine
            .awaitMountedStageVideoController(
              timeout: const Duration(seconds: 5),
            )
            .then((_) => completed = true);
        await Future<void>.microtask(() {});
        expect(completed, isFalse);

        showStage.value = false;
        await tester.pump();
        await wait;
        expect(completed, isTrue);

        await engine.dispose();
      },
    );
  });
}

class _NoAttachGateEngine extends MediaKitPlayerEngine {
  @override
  VideoController get videoController => _StubVideoController();
}
