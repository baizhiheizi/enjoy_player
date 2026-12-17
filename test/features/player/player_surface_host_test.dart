import 'package:enjoy_player/core/player/player_surface_overlay_coordinator.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_provider.dart';
import 'package:enjoy_player/features/player/application/player_engine_test_double_provider.dart';
import 'package:enjoy_player/features/player/application/player_surface_registry.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_stage_resolver.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_surface_host.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_surface_target.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_player_engine.dart';

/// Stage mapping the host under test mounts: a keyed box whose geometry and
/// element identity the assertions read. Widget building left the engine
/// (issue #664), so the seam is injected into the host instead of overridden
/// on the engine.
PlayerStageBuilder _keyedStageBuilder() =>
    (engine, {required double maxWidth, required double maxHeight}) {
      final keyed = engine as _KeyedSurfaceEngine;
      keyed.lastMaxWidth = maxWidth;
      keyed.lastMaxHeight = maxHeight;
      return ColoredBox(key: keyed.surfaceKey, color: Colors.black);
    };

class _KeyedSurfaceEngine extends FakePlayerEngine {
  final surfaceKey = GlobalKey();
  double? lastMaxWidth;
  double? lastMaxHeight;
}

class _ParklessSurfaceEngine extends _KeyedSurfaceEngine {
  @override
  bool get keepSurfaceWhenParked => false;
}

void main() {
  testWidgets(
    'target detach and reattach never reparents keyed engine surface',
    (tester) async {
      final engine = _KeyedSurfaceEngine();
      addTearDown(engine.dispose);
      final enabled = ValueNotifier<bool>(true);
      addTearDown(enabled.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: SizedBox(
                      width: 320,
                      height: 180,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: enabled,
                        builder: (context, value, _) {
                          return PlayerSurfaceTarget(
                            id: PlayerSurfaceIds.vocabularyClip,
                            enabled: value,
                            child: const ColoredBox(color: Colors.grey),
                          );
                        },
                      ),
                    ),
                  ),
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final originalElement = engine.surfaceKey.currentContext;
      expect(originalElement, isNotNull);

      enabled.value = false;
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(engine.surfaceKey.currentContext, same(originalElement));

      enabled.value = true;
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(engine.surfaceKey.currentContext, same(originalElement));
    },
  );

  testWidgets(
    'forcePark parks stage left of origin even when a target is attached',
    (tester) async {
      final engine = _KeyedSurfaceEngine();
      addTearDown(engine.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  const Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 320,
                      height: 180,
                      child: PlayerSurfaceTarget(
                        id: PlayerSurfaceIds.expandedPlayer,
                        child: ColoredBox(color: Colors.grey),
                      ),
                    ),
                  ),
                  PlayerSurfaceHost(
                    forcePark: true,
                    stageBuilder: _keyedStageBuilder(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(engine.surfaceKey.currentContext, isNotNull);

      final box =
          engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
      final origin = box.localToGlobal(Offset.zero);
      expect(origin.dx, lessThan(0));
    },
  );

  testWidgets(
    'parked YouTube surface keeps the live target size (no 320×180 shrink)',
    (tester) async {
      final engine = _KeyedSurfaceEngine();
      addTearDown(engine.dispose);
      const targetSize = Size(400, 225);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  const Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 400,
                      height: 225,
                      child: PlayerSurfaceTarget(
                        id: PlayerSurfaceIds.expandedPlayer,
                        child: ColoredBox(color: Colors.grey),
                      ),
                    ),
                  ),
                  PlayerSurfaceHost(
                    forcePark: true,
                    stageBuilder: _keyedStageBuilder(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(engine.lastMaxWidth, targetSize.width);
      expect(engine.lastMaxHeight, targetSize.height);

      final box =
          engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
      expect(box.size, targetSize);
      final origin = box.localToGlobal(Offset.zero);
      expect(origin.dx, lessThanOrEqualTo(-targetSize.width));
    },
  );

  testWidgets('overlay park then unpark does not change YouTube stage size', (
    tester,
  ) async {
    final engine = _KeyedSurfaceEngine();
    addTearDown(engine.dispose);
    final container = ProviderContainer(
      overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
    );
    addTearDown(container.dispose);
    const targetSize = Size(400, 225);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                const Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: 400,
                    height: 225,
                    child: PlayerSurfaceTarget(
                      id: PlayerSurfaceIds.expandedPlayer,
                      child: ColoredBox(color: Colors.grey),
                    ),
                  ),
                ),
                PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(engine.lastMaxWidth, targetSize.width);
    expect(engine.lastMaxHeight, targetSize.height);
    final attachedBox =
        engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
    expect(attachedBox.size, targetSize);
    expect(attachedBox.localToGlobal(Offset.zero).dx, greaterThanOrEqualTo(0));

    final token = container
        .read(playerSurfaceOverlayCoordinatorProvider.notifier)
        .acquire('cc-sheet');
    await tester.pump();
    await tester.pump();

    expect(engine.lastMaxWidth, targetSize.width);
    expect(engine.lastMaxHeight, targetSize.height);
    final parkedBox =
        engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
    expect(parkedBox.size, targetSize);
    expect(parkedBox.localToGlobal(Offset.zero).dx, lessThan(0));

    container
        .read(playerSurfaceOverlayCoordinatorProvider.notifier)
        .release(token);
    await tester.pump();
    await tester.pump();

    expect(engine.lastMaxWidth, targetSize.width);
    expect(engine.lastMaxHeight, targetSize.height);
    final restoredBox =
        engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
    expect(restoredBox.size, targetSize);
    expect(restoredBox.localToGlobal(Offset.zero).dx, greaterThanOrEqualTo(0));
  });

  testWidgets(
    'overlay coordinator token parks stage without reparenting the surface',
    (tester) async {
      final engine = _KeyedSurfaceEngine();
      addTearDown(engine.dispose);
      final container = ProviderContainer(
        overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  const Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 320,
                      height: 180,
                      child: PlayerSurfaceTarget(
                        id: PlayerSurfaceIds.expandedPlayer,
                        child: ColoredBox(color: Colors.grey),
                      ),
                    ),
                  ),
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final originalElement = engine.surfaceKey.currentContext;
      expect(originalElement, isNotNull);
      final attachedBox =
          engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
      expect(
        attachedBox.localToGlobal(Offset.zero).dx,
        greaterThanOrEqualTo(0),
      );

      final token = container
          .read(playerSurfaceOverlayCoordinatorProvider.notifier)
          .acquire('notice');
      await tester.pump();
      await tester.pump();

      expect(engine.surfaceKey.currentContext, same(originalElement));
      final parkedBox =
          engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
      expect(parkedBox.localToGlobal(Offset.zero).dx, lessThan(0));

      container
          .read(playerSurfaceOverlayCoordinatorProvider.notifier)
          .release(token);
      await tester.pump();
      await tester.pump();

      expect(engine.surfaceKey.currentContext, same(originalElement));
      final restoredBox =
          engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
      expect(
        restoredBox.localToGlobal(Offset.zero).dx,
        greaterThanOrEqualTo(0),
      );
    },
  );

  testWidgets(
    'host follows target translation even when size does not change',
    (tester) async {
      final engine = _KeyedSurfaceEngine();
      addTearDown(engine.dispose);
      final dx = ValueNotifier<double>(0);
      addTearDown(dx.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: dx,
                    builder: (context, value, _) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: Transform.translate(
                          offset: Offset(value, 0),
                          child: const SizedBox(
                            width: 320,
                            height: 180,
                            child: PlayerSurfaceTarget(
                              id: PlayerSurfaceIds.expandedPlayer,
                              child: ColoredBox(color: Colors.grey),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final before =
          engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
      final beforeDx = before.localToGlobal(Offset.zero).dx;

      dx.value = 48;
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      final after =
          engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
      expect(after.localToGlobal(Offset.zero).dx, closeTo(beforeDx + 48, 0.5));
    },
  );

  testWidgets(
    'engine that does not keep a parked surface is unmounted until attached',
    (tester) async {
      final engine = _ParklessSurfaceEngine();
      addTearDown(engine.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(engine.surfaceKey.currentContext, isNull);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  const Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: 320,
                      height: 180,
                      child: PlayerSurfaceTarget(
                        id: PlayerSurfaceIds.expandedPlayer,
                        child: ColoredBox(color: Colors.grey),
                      ),
                    ),
                  ),
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(engine.surfaceKey.currentContext, isNotNull);
      final box =
          engine.surfaceKey.currentContext!.findRenderObject()! as RenderBox;
      expect(box.localToGlobal(Offset.zero).dx, greaterThanOrEqualTo(0));
    },
  );

  testWidgets(
    'replacing the expanded-player target does not unmount a parkless surface',
    (tester) async {
      final engine = _ParklessSurfaceEngine();
      addTearDown(engine.dispose);
      final loading = ValueNotifier(true);
      addTearDown(loading.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: loading,
                    builder: (context, isLoading, _) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: isLoading ? 400 : 240,
                          height: isLoading ? 180 : 400,
                          child: PlayerSurfaceTarget(
                            id: PlayerSurfaceIds.expandedPlayer,
                            child: ColoredBox(
                              color: isLoading ? Colors.grey : Colors.blue,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final original = engine.surfaceKey.currentContext;
      expect(original, isNotNull);

      loading.value = false;
      await tester.pump();
      await tester.pump();

      expect(engine.surfaceKey.currentContext, same(original));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'transport, provider, and surface resolve the SAME engine when a test '
    'double and an owned engine are both set (issue #751)',
    (tester) async {
      final doubleEngine = _KeyedSurfaceEngine();
      final ownedEngine = _KeyedSurfaceEngine();
      addTearDown(doubleEngine.dispose);
      addTearDown(ownedEngine.dispose);

      final container = ProviderContainer(
        overrides: [
          playerEngineTestDoubleProvider.overrideWithValue(doubleEngine),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(playerControllerProvider.notifier);
      controller.ownedEngine = ownedEngine;

      final active = controller.activeEngine;
      final provided = container.read(playerEngineProvider);
      expect(
        identical(active, doubleEngine),
        isTrue,
        reason: 'precedence: test double over owned',
      );
      expect(identical(provided, active), isTrue);

      PlayerEngine? staged;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: PlayerSurfaceHost(
                stageBuilder:
                    (
                      engine, {
                      required double maxWidth,
                      required double maxHeight,
                    }) {
                      staged = engine;
                      return const ColoredBox(color: Colors.black);
                    },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(identical(staged, doubleEngine), isTrue);
      expect(
        identical(staged, active),
        isTrue,
        reason: 'the surface must mount the same engine transport drives',
      );
      expect(identical(staged, provided), isTrue);
    },
  );

  testWidgets(
    'cross-subtree same-id replacement hands off ownership without unmounting parkless surface',
    (tester) async {
      final engine = _ParklessSurfaceEngine();
      addTearDown(engine.dispose);
      final container = ProviderContainer(
        overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
      );
      addTearDown(container.dispose);

      Widget loadingOverlay(BuildContext context) => const SizedBox.shrink();
      Widget chromeOverlay(BuildContext context) =>
          const Text('CHROME_OVERLAY');
      final showChrome = ValueNotifier<bool>(false);
      addTearDown(showChrome.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: showChrome,
                    builder: (context, chrome, _) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: 390,
                          height: 220,
                          child: chrome
                              ? _ChromeTargetShell(
                                  overlayBuilder: chromeOverlay,
                                )
                              : _LoadingTargetShell(
                                  overlayBuilder: loadingOverlay,
                                ),
                        ),
                      );
                    },
                  ),
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final initialAttachment = container.read(playerSurfaceRegistryProvider);
      expect(initialAttachment, isNotNull);
      expect(initialAttachment!.id, PlayerSurfaceIds.expandedPlayer);
      final originalElement = engine.surfaceKey.currentContext;
      expect(originalElement, isNotNull);

      showChrome.value = true;
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }

      final nextAttachment = container.read(playerSurfaceRegistryProvider);
      expect(nextAttachment, isNotNull);
      expect(nextAttachment!.id, PlayerSurfaceIds.expandedPlayer);
      expect(identical(nextAttachment.owner, initialAttachment.owner), isFalse);
      expect(identical(nextAttachment.overlayBuilder, chromeOverlay), isTrue);
      expect(engine.surfaceKey.currentContext, same(originalElement));
      expect(find.text('CHROME_OVERLAY'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'enabled true -> false -> true at unchanged geometry re-attaches parkless surface',
    (tester) async {
      final engine = _ParklessSurfaceEngine();
      addTearDown(engine.dispose);
      final container = ProviderContainer(
        overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
      );
      addTearDown(container.dispose);
      final enabled = ValueNotifier<bool>(true);
      addTearDown(enabled.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: enabled,
                    builder: (context, value, _) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: 320,
                          height: 180,
                          child: PlayerSurfaceTarget(
                            id: PlayerSurfaceIds.expandedPlayer,
                            enabled: value,
                            child: const ColoredBox(color: Colors.grey),
                          ),
                        ),
                      );
                    },
                  ),
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(container.read(playerSurfaceRegistryProvider), isNotNull);
      expect(engine.surfaceKey.currentContext, isNotNull);

      enabled.value = false;
      for (var i = 0; i < 3; i++) {
        await tester.pump();
      }
      expect(container.read(playerSurfaceRegistryProvider), isNull);
      expect(engine.surfaceKey.currentContext, isNull);

      enabled.value = true;
      await tester.pump();
      await tester.pump();

      expect(container.read(playerSurfaceRegistryProvider), isNotNull);
      expect(engine.surfaceKey.currentContext, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'updating overlayBuilder without geometry change updates registry',
    (tester) async {
      final engine = _ParklessSurfaceEngine();
      addTearDown(engine.dispose);
      final container = ProviderContainer(
        overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
      );
      addTearDown(container.dispose);

      Widget overlayA(BuildContext context) => const Text('OVERLAY_A');
      Widget overlayB(BuildContext context) => const Text('OVERLAY_B');
      final useB = ValueNotifier<bool>(false);
      addTearDown(useB.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: useB,
                    builder: (context, value, _) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: 320,
                          height: 180,
                          child: PlayerSurfaceTarget(
                            id: PlayerSurfaceIds.expandedPlayer,
                            overlayBuilder: value ? overlayB : overlayA,
                            child: const ColoredBox(color: Colors.grey),
                          ),
                        ),
                      );
                    },
                  ),
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(
        identical(
          container.read(playerSurfaceRegistryProvider)?.overlayBuilder,
          overlayA,
        ),
        isTrue,
      );

      useB.value = true;
      await tester.pump();
      await tester.pump();

      expect(
        identical(
          container.read(playerSurfaceRegistryProvider)?.overlayBuilder,
          overlayB,
        ),
        isTrue,
      );
      expect(find.text('OVERLAY_B'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('PlayerSurfaceRegistry.update ignores calls from non-owner', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final registry = container.read(playerSurfaceRegistryProvider.notifier);
    final ownerA = Object();
    final ownerB = Object();

    registry.attach(
      PlayerSurfaceAttachment(
        id: PlayerSurfaceIds.expandedPlayer,
        owner: ownerA,
        offset: Offset.zero,
        size: const Size(320, 180),
      ),
    );
    final before = container.read(playerSurfaceRegistryProvider);

    registry.update(
      id: PlayerSurfaceIds.expandedPlayer,
      owner: ownerB,
      size: const Size(999, 999),
    );

    expect(container.read(playerSurfaceRegistryProvider), same(before));
  });

  testWidgets(
    'vocabularyClip detach immediately restores expandedPlayer without null gap',
    (tester) async {
      final engine = _ParklessSurfaceEngine();
      addTearDown(engine.dispose);
      final container = ProviderContainer(
        overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
      );
      addTearDown(container.dispose);

      final emissions = <String?>[];
      container.listen<PlayerSurfaceAttachment?>(
        playerSurfaceRegistryProvider,
        (prev, next) => emissions.add(next?.id),
      );

      final showClip = ValueNotifier<bool>(false);
      addTearDown(showClip.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  const Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: 320,
                      height: 180,
                      child: PlayerSurfaceTarget(
                        id: PlayerSurfaceIds.expandedPlayer,
                        child: ColoredBox(color: Colors.grey),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: showClip,
                    builder: (context, visible, _) {
                      if (!visible) return const SizedBox.shrink();
                      return const Align(
                        alignment: Alignment.bottomRight,
                        child: SizedBox(
                          width: 240,
                          height: 135,
                          child: PlayerSurfaceTarget(
                            id: PlayerSurfaceIds.vocabularyClip,
                            child: ColoredBox(color: Colors.blue),
                          ),
                        ),
                      );
                    },
                  ),
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(
        container.read(playerSurfaceRegistryProvider)?.id,
        PlayerSurfaceIds.expandedPlayer,
      );
      final originalElement = engine.surfaceKey.currentContext;
      expect(originalElement, isNotNull);

      showClip.value = true;
      await tester.pump();
      await tester.pump();

      final clipAttachment = container.read(playerSurfaceRegistryProvider);
      expect(clipAttachment, isNotNull);
      expect(clipAttachment!.id, PlayerSurfaceIds.vocabularyClip);

      emissions.clear();
      showClip.value = false;
      await tester.pump();
      await tester.pump();

      expect(
        emissions,
        <String?>[PlayerSurfaceIds.expandedPlayer],
        reason: 'detach of vocabularyClip must promote expandedPlayer directly',
      );
      expect(
        container.read(playerSurfaceRegistryProvider)?.id,
        PlayerSurfaceIds.expandedPlayer,
      );
      expect(engine.surfaceKey.currentContext, same(originalElement));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'expandedPlayer relayout during active vocabularyClip never steals ownership',
    (tester) async {
      final engine = _KeyedSurfaceEngine();
      addTearDown(engine.dispose);
      final container = ProviderContainer(
        overrides: [playerEngineTestDoubleProvider.overrideWithValue(engine)],
      );
      addTearDown(container.dispose);

      final showClip = ValueNotifier<bool>(false);
      final expandedSize = ValueNotifier<Size>(const Size(320, 180));
      addTearDown(showClip.dispose);
      addTearDown(expandedSize.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  Align(
                    alignment: Alignment.topLeft,
                    child: ValueListenableBuilder<Size>(
                      valueListenable: expandedSize,
                      builder: (context, size, _) {
                        return SizedBox(
                          width: size.width,
                          height: size.height,
                          child: const PlayerSurfaceTarget(
                            id: PlayerSurfaceIds.expandedPlayer,
                            child: ColoredBox(color: Colors.grey),
                          ),
                        );
                      },
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: showClip,
                    builder: (context, visible, _) {
                      if (!visible) return const SizedBox.shrink();
                      return const Align(
                        alignment: Alignment.bottomRight,
                        child: SizedBox(
                          width: 240,
                          height: 135,
                          child: PlayerSurfaceTarget(
                            id: PlayerSurfaceIds.vocabularyClip,
                            child: ColoredBox(color: Colors.blue),
                          ),
                        ),
                      );
                    },
                  ),
                  PlayerSurfaceHost(stageBuilder: _keyedStageBuilder()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      showClip.value = true;
      await tester.pump();
      await tester.pump();

      final clipAttachment = container.read(playerSurfaceRegistryProvider);
      expect(clipAttachment, isNotNull);
      expect(clipAttachment!.id, PlayerSurfaceIds.vocabularyClip);

      var emissionsDuringRelayout = 0;
      final sub = container.listen<PlayerSurfaceAttachment?>(
        playerSurfaceRegistryProvider,
        (prev, next) => emissionsDuringRelayout++,
      );
      addTearDown(sub.close);

      expandedSize.value = const Size(480, 270);
      for (var i = 0; i < 3; i++) {
        await tester.pump();
      }

      final afterRelayout = container.read(playerSurfaceRegistryProvider);
      expect(afterRelayout, same(clipAttachment));
      expect(emissionsDuringRelayout, 0);
      expect(engine.lastMaxWidth, 240);
      expect(engine.lastMaxHeight, 135);

      showClip.value = false;
      await tester.pump();
      await tester.pump();

      final restored = container.read(playerSurfaceRegistryProvider);
      expect(restored?.id, PlayerSurfaceIds.expandedPlayer);
      expect(restored?.size, const Size(480, 270));
      expect(engine.lastMaxWidth, 480);
      expect(engine.lastMaxHeight, 270);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'PlayerSurfaceRegistry arbitration enforces precedence and newest tie-break',
    () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final registry = container.read(playerSurfaceRegistryProvider.notifier);

      final loadingOwner = Object();
      final expandedOwnerA = Object();
      final expandedOwnerB = Object();
      final clipOwner = Object();

      registry.attach(
        PlayerSurfaceAttachment(
          id: PlayerSurfaceIds.expandedPlayerLoading,
          owner: loadingOwner,
          offset: Offset.zero,
          size: const Size(100, 100),
        ),
      );
      expect(
        container.read(playerSurfaceRegistryProvider)?.owner,
        same(loadingOwner),
      );

      registry.attach(
        PlayerSurfaceAttachment(
          id: PlayerSurfaceIds.expandedPlayer,
          owner: expandedOwnerA,
          offset: Offset.zero,
          size: const Size(200, 100),
        ),
      );
      expect(
        container.read(playerSurfaceRegistryProvider)?.owner,
        same(expandedOwnerA),
      );

      registry.attach(
        PlayerSurfaceAttachment(
          id: PlayerSurfaceIds.expandedPlayer,
          owner: expandedOwnerB,
          offset: Offset.zero,
          size: const Size(300, 100),
        ),
      );
      expect(
        container.read(playerSurfaceRegistryProvider)?.owner,
        same(expandedOwnerB),
      );

      registry.attach(
        PlayerSurfaceAttachment(
          id: PlayerSurfaceIds.vocabularyClip,
          owner: clipOwner,
          offset: Offset.zero,
          size: const Size(240, 135),
        ),
      );
      expect(
        container.read(playerSurfaceRegistryProvider)?.owner,
        same(clipOwner),
      );

      registry.update(
        id: PlayerSurfaceIds.expandedPlayer,
        owner: expandedOwnerB,
        size: const Size(360, 200),
      );
      expect(
        container.read(playerSurfaceRegistryProvider)?.owner,
        same(clipOwner),
      );

      registry.detach(PlayerSurfaceIds.vocabularyClip, clipOwner);
      expect(
        container.read(playerSurfaceRegistryProvider)?.owner,
        same(expandedOwnerB),
      );
      expect(
        container.read(playerSurfaceRegistryProvider)?.size,
        const Size(360, 200),
      );

      registry.detach(PlayerSurfaceIds.expandedPlayer, expandedOwnerB);
      expect(
        container.read(playerSurfaceRegistryProvider)?.owner,
        same(expandedOwnerA),
      );

      registry.detach(PlayerSurfaceIds.expandedPlayer, expandedOwnerA);
      expect(
        container.read(playerSurfaceRegistryProvider)?.owner,
        same(loadingOwner),
      );

      registry.detach(PlayerSurfaceIds.expandedPlayerLoading, loadingOwner);
      expect(container.read(playerSurfaceRegistryProvider), isNull);
    },
  );

  test(
    'PlayerSurfaceRegistry.update implicitly attaches missing entry when full geometry is supplied',
    () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final owner = Object();
      Widget overlay(BuildContext context) => const SizedBox.shrink();

      container
          .read(playerSurfaceRegistryProvider.notifier)
          .update(
            id: PlayerSurfaceIds.expandedPlayer,
            owner: owner,
            size: const Size(320, 180),
          );
      expect(container.read(playerSurfaceRegistryProvider), isNull);

      container
          .read(playerSurfaceRegistryProvider.notifier)
          .update(
            id: PlayerSurfaceIds.expandedPlayer,
            owner: owner,
            offset: const Offset(12, 24),
            size: const Size(320, 180),
            overlayBuilder: overlay,
          );
      final attached = container.read(playerSurfaceRegistryProvider);
      expect(attached?.id, PlayerSurfaceIds.expandedPlayer);
      expect(attached?.owner, same(owner));
      expect(attached?.offset, const Offset(12, 24));
      expect(attached?.size, const Size(320, 180));
      expect(attached?.overlayBuilder, same(overlay));

      container.invalidate(playerSurfaceRegistryProvider);
      expect(container.read(playerSurfaceRegistryProvider), isNull);

      container
          .read(playerSurfaceRegistryProvider.notifier)
          .update(
            id: PlayerSurfaceIds.expandedPlayer,
            owner: owner,
            offset: const Offset(20, 40),
            size: const Size(480, 270),
            clearOverlay: true,
          );
      final healed = container.read(playerSurfaceRegistryProvider);
      expect(healed?.id, PlayerSurfaceIds.expandedPlayer);
      expect(healed?.owner, same(owner));
      expect(healed?.offset, const Offset(20, 40));
      expect(healed?.size, const Size(480, 270));
      expect(healed?.overlayBuilder, isNull);
    },
  );
}

class _LoadingTargetShell extends StatelessWidget {
  const _LoadingTargetShell({required this.overlayBuilder});

  final PlayerSurfaceOverlayBuilder overlayBuilder;

  @override
  Widget build(BuildContext context) {
    return PlayerSurfaceTarget(
      id: PlayerSurfaceIds.expandedPlayer,
      overlayBuilder: overlayBuilder,
      child: const ColoredBox(color: Colors.black),
    );
  }
}

class _ChromeTargetShell extends StatelessWidget {
  const _ChromeTargetShell({required this.overlayBuilder});

  final PlayerSurfaceOverlayBuilder overlayBuilder;

  @override
  Widget build(BuildContext context) {
    return PlayerSurfaceTarget(
      id: PlayerSurfaceIds.expandedPlayer,
      overlayBuilder: overlayBuilder,
      child: const ColoredBox(color: Colors.black),
    );
  }
}
