import 'dart:async';

import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/core/platform/linux_platform_availability.dart';
import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_player_engine.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_rev.dart';
import 'package:enjoy_player/features/player/application/player_engine_slot.dart';
import 'package:enjoy_player/core/media/playable_source.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_player_engine.dart';

class _GatedEvictionYoutubeEngine extends YoutubePlayerEngine {
  _GatedEvictionYoutubeEngine({
    required this.detachGate,
    required this.detachEntered,
  });

  final Completer<void> detachGate;
  final Completer<void> detachEntered;
  bool disposeCalled = false;

  @override
  Future<void> awaitSurfaceDetached() async {
    if (!detachEntered.isCompleted) detachEntered.complete();
    await detachGate.future;
  }

  @override
  Future<void> dispose() async {
    disposeCalled = true;
    await super.dispose();
  }
}

void main() {
  late ProviderContainer container;
  late List<FakePlayerEngine> fakes;
  late PlayerEngine? testDouble;
  late int allocations;
  late PlayerEngineSlot slot;

  FakePlayerEngine makeFake() {
    final fake = FakePlayerEngine();
    fakes.add(fake);
    return fake;
  }

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
    fakes = [];
    addTearDown(() async {
      for (final fake in fakes) {
        await fake.dispose();
      }
    });
    testDouble = null;
    allocations = 0;
    slot = PlayerEngineSlot(
      bumpRev: () => container.read(playerEngineRevProvider.notifier).bump(),
      testDouble: () => testDouble,
      allocateDefault: () {
        allocations++;
        return makeFake();
      },
      isDisposed: () => false,
    );
  });

  test('precedence: test double wins over owned; owned is the fallback', () {
    final doubleEngine = makeFake();
    final ownedEngine = makeFake();
    testDouble = doubleEngine;
    slot.setOwned(ownedEngine);

    expect(identical(slot.resolve(), doubleEngine), isTrue);
    expect(identical(slot.resolveOrNull(), doubleEngine), isTrue);

    testDouble = null;
    expect(identical(slot.resolve(), ownedEngine), isTrue);
    expect(identical(slot.resolveOrNull(), ownedEngine), isTrue);
    expect(allocations, 0, reason: 'owned present — no lazy default');
  });

  test('resolveOrNull stops before the allocating tail (widget builds)', () {
    expect(slot.resolveOrNull(), isNull);
    expect(
      slot.owned,
      isNull,
      reason: 'must not allocate during a widget build',
    );
    expect(allocations, 0);
    expect(container.read(playerEngineRevProvider), 0);
  });

  test('resolve allocates the lazy default once and bumps deferred', () async {
    final first = slot.resolve();
    expect(identical(slot.owned, first), isTrue);
    expect(allocations, 1);
    expect(container.read(playerEngineRevProvider), 0);
    await pumpEventQueue();
    expect(container.read(playerEngineRevProvider), 1);

    final second = slot.resolve();
    expect(identical(second, first), isTrue);
    expect(allocations, 1);
    await pumpEventQueue();
    expect(
      container.read(playerEngineRevProvider),
      1,
      reason: 'no identity change — no bump',
    );
  });

  test('the lazy tail never allocates over a test double', () {
    final doubleEngine = makeFake();
    testDouble = doubleEngine;

    expect(identical(slot.resolve(), doubleEngine), isTrue);
    expect(allocations, 0);
    expect(slot.owned, isNull);
  });

  test('setOwned bumps synchronously only when the slot actually changes', () {
    final first = makeFake();
    final second = makeFake();

    slot.setOwned(first);
    expect(container.read(playerEngineRevProvider), 1);

    slot.setOwned(first);
    expect(container.read(playerEngineRevProvider), 1);

    slot.setOwned(second);
    expect(container.read(playerEngineRevProvider), 2);
  });

  test('the raw owned seam writes the slot without bumping the rev', () {
    final seam = makeFake();

    slot.owned = seam;

    expect(identical(slot.owned, seam), isTrue);
    expect(
      container.read(playerEngineRevProvider),
      0,
      reason: 'mirrors the controller.ownedEngine = … test seam',
    );
  });

  test('the deferred bump never fires after the owner is disposed', () async {
    final disposedSlot = PlayerEngineSlot(
      bumpRev: () => container.read(playerEngineRevProvider.notifier).bump(),
      testDouble: () => testDouble,
      allocateDefault: makeFake,
      isDisposed: () => true,
    );

    disposedSlot.resolve();
    await pumpEventQueue();
    expect(
      container.read(playerEngineRevProvider),
      0,
      reason: 'touching Ref after dispose would assert',
    );
  });

  test('eviction mid-awaitSurfaceDetached serializes prepareNativeBackend for '
      'concurrent open', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final openGate = SingleFlightGate();
    final guardedSlot = PlayerEngineSlot(
      bumpRev: () => container.read(playerEngineRevProvider.notifier).bump(),
      testDouble: () => null,
      allocateDefault: MediaKitPlayerEngine.new,
      isDisposed: () => false,
      currentOpenGeneration: () => openGate.generation,
      abandonPendingOpen: openGate.bump,
      hasSession: () => false,
      evictionDelay: () => const Duration(milliseconds: 10),
      resolveYoutubeAvailability: () async => const YouTubeAvailable(),
    );

    final detachGate = Completer<void>();
    final detachEntered = Completer<void>();
    final warmed = _GatedEvictionYoutubeEngine(
      detachGate: detachGate,
      detachEntered: detachEntered,
    );
    addTearDown(() async {
      if (!detachGate.isCompleted) detachGate.complete();
      await guardedSlot.owned?.dispose();
    });

    guardedSlot.owned = warmed;
    guardedSlot.warmYoutubeSurface();

    await detachEntered.future;
    expect(
      guardedSlot.owned,
      isNull,
      reason: 'eviction cleared owned before awaiting surface detach',
    );

    final gen = openGate.bump();
    guardedSlot.markOpenInFlight(gen);
    guardedSlot.cancelEviction();

    final openDone = Completer<bool>();
    unawaited(
      guardedSlot
          .ensureForPlayableSource(
            playable: const LocalFilePlayableSource('file:///tmp/a.mp4'),
            openGeneration: gen,
          )
          .then(openDone.complete),
    );

    await pumpEventQueue();
    final installed = guardedSlot.owned;
    expect(installed, isA<MediaKitPlayerEngine>());
    expect(
      (installed as MediaKitPlayerEngine).nativeBackendAllowed,
      isFalse,
      reason:
          'prepareNativeBackend must wait until evicted WebView detach settles',
    );
    expect(openDone.isCompleted, isFalse);

    detachGate.complete();
    expect(await openDone.future, isTrue);
    expect(installed.nativeBackendAllowed, isTrue);
    expect(warmed.disposeCalled, isTrue);
  });

  test(
    'abandonPendingOpen clears isOpenInFlight so warmYoutubeSurface stays live',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final openGate = SingleFlightGate();
      final guardedSlot = PlayerEngineSlot(
        bumpRev: () => container.read(playerEngineRevProvider.notifier).bump(),
        testDouble: () => null,
        allocateDefault: MediaKitPlayerEngine.new,
        isDisposed: () => false,
        currentOpenGeneration: () => openGate.generation,
        abandonPendingOpen: openGate.bump,
        hasSession: () => false,
        evictionDelay: () => const Duration(minutes: 3),
        resolveYoutubeAvailability: () async => const YouTubeAvailable(),
      );
      addTearDown(() async {
        guardedSlot.cancelEviction();
        await guardedSlot.owned?.dispose();
      });

      final gen1 = openGate.bump();
      guardedSlot.markOpenInFlight(gen1);
      expect(guardedSlot.isOpenInFlight, isTrue);

      guardedSlot.warmYoutubeSurface();
      expect(guardedSlot.owned, isNull);

      openGate.bump();
      expect(
        guardedSlot.isOpenInFlight,
        isFalse,
        reason: 'bumping generation must immediately drop the stale latch',
      );

      guardedSlot.warmYoutubeSurface();
      expect(guardedSlot.owned, isA<YoutubePlayerEngine>());

      final gen2 = openGate.bump();
      guardedSlot.markOpenInFlight(gen2);
      guardedSlot.clearOpenInFlightIfCurrent(gen1);
      expect(
        guardedSlot.isOpenInFlight,
        isTrue,
        reason: 'stale open finally must not clear a newer open latch',
      );

      guardedSlot.clearOpenInFlightIfCurrent(gen2);
      expect(guardedSlot.isOpenInFlight, isFalse);
    },
  );

  test(
    'superseded swap does not overwrite a newer engine installed during settle',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final openGate = SingleFlightGate();
      final guardedSlot = PlayerEngineSlot(
        bumpRev: () => container.read(playerEngineRevProvider.notifier).bump(),
        testDouble: () => null,
        allocateDefault: MediaKitPlayerEngine.new,
        isDisposed: () => false,
        currentOpenGeneration: () => openGate.generation,
        abandonPendingOpen: openGate.bump,
        hasSession: () => false,
        resolveYoutubeAvailability: () async => const YouTubeAvailable(),
      );
      final prior = _GatedSwapFakeEngine();
      final newer = makeFake();
      fakes.add(prior);
      guardedSlot.setOwned(prior);

      final gen1 = openGate.bump();
      final firstSwap = guardedSlot.ensureForPlayableSource(
        playable: const YoutubePlayableSource('abcdefghijk'),
        openGeneration: gen1,
        youtubeAvailability: const YouTubeAvailable(),
      );
      await prior.detachEntered.future;

      final replacement = guardedSlot.owned;
      expect(replacement, isA<YoutubePlayerEngine>());

      openGate.bump();
      guardedSlot.setOwned(newer);
      prior.surfaceDetachGate!.complete();

      expect(await firstSwap, isFalse);
      expect(identical(guardedSlot.owned, newer), isTrue);
    },
  );

  test(
    'superseded swap restores priorOwned when slot still holds replacement',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final openGate = SingleFlightGate();
      final guardedSlot = PlayerEngineSlot(
        bumpRev: () => container.read(playerEngineRevProvider.notifier).bump(),
        testDouble: () => null,
        allocateDefault: MediaKitPlayerEngine.new,
        isDisposed: () => false,
        currentOpenGeneration: () => openGate.generation,
        abandonPendingOpen: openGate.bump,
        hasSession: () => false,
        resolveYoutubeAvailability: () async => const YouTubeAvailable(),
      );
      final prior = _GatedSwapFakeEngine();
      fakes.add(prior);
      guardedSlot.setOwned(prior);

      final gen1 = openGate.bump();
      final firstSwap = guardedSlot.ensureForPlayableSource(
        playable: const YoutubePlayableSource('abcdefghijk'),
        openGeneration: gen1,
        youtubeAvailability: const YouTubeAvailable(),
      );
      await prior.detachEntered.future;

      openGate.bump();
      prior.surfaceDetachGate!.complete();

      expect(await firstSwap, isFalse);
      expect(identical(guardedSlot.owned, prior), isTrue);
    },
  );

  test(
    'discardWithoutAwaiting catches async dispose failure without leaking',
    () async {
      final errors = <Object>[];
      final engine = _ThrowingDisposeFakeEngine();

      await runZonedGuarded(
        () async {
          slot.discardWithoutAwaiting(engine);
          await pumpEventQueue();
        },
        (error, _) {
          errors.add(error);
        },
      );

      expect(engine.disposeCalled, isTrue);
      expect(errors, isEmpty);
    },
  );
}

class _GatedSwapFakeEngine extends FakePlayerEngine {
  _GatedSwapFakeEngine() {
    surfaceDetachGate = Completer<void>();
  }

  final Completer<void> detachEntered = Completer<void>();

  @override
  Future<void> awaitSurfaceDetached() async {
    if (!detachEntered.isCompleted) detachEntered.complete();
    await super.awaitSurfaceDetached();
  }
}

class _ThrowingDisposeFakeEngine extends FakePlayerEngine {
  bool disposeCalled = false;

  @override
  Future<void> dispose() async {
    disposeCalled = true;
    await super.dispose();
    throw StateError('dispose boom');
  }
}
