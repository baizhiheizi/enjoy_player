import 'dart:async';

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/core/window/window_fullscreen_provider.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_cheatsheet_open.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_definitions.dart';
import 'package:enjoy_player/features/hotkeys/presentation/app_hotkeys_keyboard_listener.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_capture_dialog.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_focus_policy.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../fakes/fakes.dart';

class _PlatformResetter extends StatefulWidget {
  const _PlatformResetter({required this.child});

  final Widget child;

  @override
  State<_PlatformResetter> createState() => _PlatformResetterState();
}

class _PlatformResetterState extends State<_PlatformResetter> {
  @override
  void dispose() {
    debugDefaultTargetPlatformOverride = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _RecordingHotkeysCtrl extends HotkeysCtrl {
  _RecordingHotkeysCtrl(this.bindings);

  /// action id → binding string. Missing ids fall back to defaultKeys.
  final Map<String, String> bindings;

  @override
  Future<Map<String, String>> build() async => bindings;

  @override
  String effectiveKeys(String actionId) {
    final override = bindings[actionId];
    if (override != null && override.isNotEmpty) return override;
    final def = hotkeyDefinitionMap[actionId];
    return def?.defaultKeys ?? '';
  }
}

class _Harness {
  _Harness({
    required this.tester,
    required this.router,
    required this.container,
    required this.hotkeysCtrl,
    required this.fullscreen,
    required this.echoSession,
    required this.vocabSession,
    required this.playerCtrl,
    required this.playerInteractions,
    required this.playerPrefs,
    required this.rootNavigatorKey,
  });

  final WidgetTester tester;
  final GoRouter router;
  final ProviderContainer container;
  final _RecordingHotkeysCtrl hotkeysCtrl;
  final FakeWindowFullscreen fullscreen;
  final FakeEchoPracticeSession echoSession;
  final FakeVocabularyReviewSession vocabSession;
  final FakePlayerController playerCtrl;
  final FakePlayerInteractions playerInteractions;
  final FakePlayerPreferencesCtrl playerPrefs;

  /// Root navigator key wired into the test [GoRouter] so individual tests can
  /// push pages onto the same stack that [Navigator.pop] walks in production.
  final GlobalKey<NavigatorState> rootNavigatorKey;
}

Future<_Harness> _mountHarness(
  WidgetTester tester, {
  String initialLocation = '/library',
  Map<String, String> customBindings = const {},
  PlaybackSession? session,
  double initialRate = 1.0,
}) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;

  hotkeysCheatsheetOpen.value = false;
  addTearDown(() => hotkeysCheatsheetOpen.value = false);

  final hotkeys = _RecordingHotkeysCtrl(customBindings);

  final fakeFullscreen = FakeWindowFullscreen(fullscreen: false);
  final fakeEchoSession = FakeEchoPracticeSession();
  final fakeVocab = FakeVocabularyReviewSession();
  final fakePlayer = FakePlayerController(sessionOverride: session);
  late FakePlayerInteractions fakeInteractions;
  final fakePrefs = FakePlayerPreferencesCtrl(initialRate: initialRate);

  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'test-root');

  late GoRouter router;
  router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation,
    routes: [
      ShellRoute(
        navigatorKey: enjoyShellNavigatorKey,
        builder: (context, state, child) => Scaffold(body: child),
        routes: [
          GoRoute(
            path: '/library',
            builder: (_, _) => const Scaffold(body: Text('library')),
          ),
          GoRoute(
            path: '/player/:mediaId',
            builder: (_, _) => const Scaffold(body: Text('player')),
          ),
          GoRoute(
            path: '/craft',
            builder: (_, _) => const Scaffold(body: Text('craft')),
          ),
          GoRoute(
            path: '/settings',
            builder: (_, _) => const Scaffold(body: Text('settings')),
          ),
          GoRoute(
            path: '/sign-in',
            builder: (_, _) => const Scaffold(body: Text('sign-in')),
          ),
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('home')),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  final container = ProviderContainer(
    overrides: [
      hotkeysCtrlProvider.overrideWith(() => hotkeys),
      windowFullscreenProvider.overrideWith(() => fakeFullscreen),
      echoPracticeSessionProvider.overrideWith(() => fakeEchoSession),
      vocabularyReviewSessionProvider.overrideWith(() => fakeVocab),
      playerControllerProvider.overrideWith(() => fakePlayer),
      playerInteractionsProvider.overrideWith(
        (ref) => fakeInteractions = FakePlayerInteractions(ref),
      ),
      playerPreferencesCtrlProvider.overrideWith(() => fakePrefs),
      appRouterProvider.overrideWithValue(router),
    ],
  );
  addTearDown(container.dispose);

  container.read(hotkeysCtrlProvider.notifier);
  container.read(windowFullscreenProvider.notifier);
  container.read(echoPracticeSessionProvider.notifier);
  container.read(vocabularyReviewSessionProvider.notifier);
  container.read(playerControllerProvider.notifier);
  container.read(playerInteractionsProvider);
  container.read(playerPreferencesCtrlProvider.notifier);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: _PlatformResetter(
        child: MaterialApp.router(
          scaffoldMessengerKey: appScaffoldMessengerKey,
          routerConfig: router,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) =>
              AppHotkeysKeyboardListener(child: child ?? const SizedBox()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return _Harness(
    tester: tester,
    router: router,
    container: container,
    hotkeysCtrl: hotkeys,
    fullscreen: fakeFullscreen,
    echoSession: fakeEchoSession,
    vocabSession: fakeVocab,
    playerCtrl: fakePlayer,
    playerInteractions: fakeInteractions,
    playerPrefs: fakePrefs,
    rootNavigatorKey: rootKey,
  );
}

/// The Flutter [HardwareKeyboard] tracks pressed state in
/// `_pressedKeys: Map<PhysicalKeyboardKey, LogicalKeyboardKey>`. Using
/// `PhysicalKeyboardKey(0)` for every event overwrites earlier entries when we
/// dispatch a sequence (press controlLeft, then k — both keys map to key 0 in
/// the map, so pressing `k` wipes the controlLeft entry and `isControlPressed`
/// returns false inside the handler). Pick a unique non-zero physical key per
/// logical key (mirroring the platform constants) so the map is updated as the
/// engine would.
PhysicalKeyboardKey _physicalFor(LogicalKeyboardKey logical) {
  switch (logical) {
    case LogicalKeyboardKey.controlLeft:
      return PhysicalKeyboardKey.controlLeft;
    case LogicalKeyboardKey.controlRight:
      return PhysicalKeyboardKey.controlRight;
    case LogicalKeyboardKey.shiftLeft:
      return PhysicalKeyboardKey.shiftLeft;
    case LogicalKeyboardKey.shiftRight:
      return PhysicalKeyboardKey.shiftRight;
    case LogicalKeyboardKey.altLeft:
      return PhysicalKeyboardKey.altLeft;
    case LogicalKeyboardKey.altRight:
      return PhysicalKeyboardKey.altRight;
    case LogicalKeyboardKey.metaLeft:
      return PhysicalKeyboardKey.metaLeft;
    case LogicalKeyboardKey.metaRight:
      return PhysicalKeyboardKey.metaRight;
  }
  return PhysicalKeyboardKey(0x10000000 | (logical.keyId & 0x0fffffff));
}

void _press(LogicalKeyboardKey key, {String? character}) {
  HardwareKeyboard.instance.handleKeyEvent(
    KeyDownEvent(
      physicalKey: _physicalFor(key),
      logicalKey: key,
      character: character,
      timeStamp: Duration.zero,
    ),
  );
}

void _release(LogicalKeyboardKey key) {
  HardwareKeyboard.instance.handleKeyEvent(
    KeyUpEvent(
      physicalKey: _physicalFor(key),
      logicalKey: key,
      timeStamp: Duration.zero,
    ),
  );
}

Future<void> _stroke(
  WidgetTester tester,
  List<LogicalKeyboardKey> modifiers,
  LogicalKeyboardKey main, {
  String? character,
}) async {
  for (final m in modifiers) {
    _press(m);
  }
  _press(main, character: character);
  await tester.pump();
  _release(main);
  for (final m in modifiers.reversed) {
    _release(m);
  }
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    hotkeysCheatsheetOpen.value = false;
  });

  tearDown(() async {
    HardwareKeyboard.instance.clearState();
  });

  group('early-return paths', () {
    testWidgets('KeyUpEvent is ignored (returns false)', (tester) async {
      await _mountHarness(tester);
      HardwareKeyboard.instance.handleKeyEvent(
        const KeyUpEvent(
          physicalKey: PhysicalKeyboardKey(0),
          logicalKey: LogicalKeyboardKey.escape,
          timeStamp: Duration.zero,
        ),
      );
      await tester.pump();
      expect(find.text('library'), findsOneWidget);
    });

    testWidgets('editable text focus blocks global hotkeys', (tester) async {
      await _mountHarness(tester, initialLocation: '/');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: ProviderScope.containerOf(
            tester.element(find.byType(MaterialApp)),
          ),
          child: MaterialApp(
            scaffoldMessengerKey: appScaffoldMessengerKey,
            home: const Scaffold(
              body: TextField(
                autofocus: true,
                decoration: InputDecoration(hintText: 'search'),
              ),
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pump();
      expect(primaryFocusBlocksGlobalHotkeys(), isTrue);

      await _stroke(
        tester,
        [LogicalKeyboardKey.controlLeft],
        LogicalKeyboardKey.comma,
        character: ',',
      );
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
    });
  });

  group('global.help', () {
    testWidgets('opens HotkeysHelpDialog', (tester) async {
      await _mountHarness(tester);
      await _stroke(
        tester,
        [LogicalKeyboardKey.shiftLeft],
        LogicalKeyboardKey.slash,
        character: '/',
      );
      await tester.pumpAndSettle();
      expect(find.text('Keyboard shortcuts'), findsOneWidget);
      expect(hotkeysCheatsheetOpen.value, isTrue);
      addTearDown(() {
        if (hotkeysCheatsheetOpen.value) hotkeysCheatsheetOpen.value = false;
      });
    });

    testWidgets('closes already-open cheatsheet', (tester) async {
      final harness = await _mountHarness(tester);
      hotkeysCheatsheetOpen.value = true;
      await _stroke(
        tester,
        [LogicalKeyboardKey.shiftLeft],
        LogicalKeyboardKey.slash,
        character: '/',
      );
      await tester.pumpAndSettle();
      expect(harness.echoSession.cancelRecordingCalls(), 0);
    });
  });

  group('player playback rate (slowDown / speedUp)', () {
    testWidgets('shift+comma → registry slowDown command applies 0.95', (
      tester,
    ) async {
      final harness = await _mountHarness(
        tester,
        session: _videoSession(),
        initialRate: 1.0,
      );
      await _stroke(
        tester,
        [LogicalKeyboardKey.shiftLeft],
        LogicalKeyboardKey.comma,
        character: ',',
      );
      await tester.pump();
      expect(harness.playerPrefs.setPlaybackRateCalls, [0.95]);
    });
  });

  group('unmatched key returns false', () {
    testWidgets('z (unbound) does not trigger anything', (tester) async {
      final harness = await _mountHarness(tester, session: _videoSession());
      await _stroke(tester, [], LogicalKeyboardKey.keyZ, character: 'z');
      await tester.pump();
      expect(harness.playerCtrl.togglePlayCalls(), 0);
      expect(harness.playerInteractions.prevLineCalls, 0);
      expect(harness.playerInteractions.nextLineCalls, 0);
      expect(harness.fullscreen.toggleCalls(), 0);
      expect(harness.router.state.uri.path, '/library');
    });
  });

  group('custom binding override', () {
    testWidgets('user remapped global.craft to ctrl+shift+k still routes', (
      tester,
    ) async {
      final harness = await _mountHarness(
        tester,
        customBindings: const {'global.craft': 'ctrl+shift+k'},
      );
      await _stroke(
        tester,
        [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.shiftLeft],
        LogicalKeyboardKey.keyK,
        character: 'k',
      );
      await tester.pumpAndSettle();
      expect(harness.router.state.uri.path, '/craft');
    });
  });

  group('hotkey capture dialog gate', () {
    testWidgets(
      'blocks global shortcuts (c, ?, Ctrl+,, Ctrl+K) while capturing',
      (tester) async {
        final harness = await _mountHarness(
          tester,
          initialLocation: '/library',
        );
        hotkeyCaptureActive.value = false;
        addTearDown(() => hotkeyCaptureActive.value = false);

        final navCtx = harness.rootNavigatorKey.currentContext!;
        String? captured;
        unawaited(
          showDialog<String?>(
            context: navCtx,
            builder: (_) => const HotkeyCaptureDialog(),
          ).then((v) => captured = v),
        );
        await tester.pumpAndSettle();

        expect(hotkeyCaptureActive.value, isTrue);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.comma);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.comma);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();

        expect(captured, 'ctrl+comma');
        expect(harness.router.state.uri.path, '/library');
        expect(hotkeysCheatsheetOpen.value, isFalse);

        captured = null;
        unawaited(
          showDialog<String?>(
            context: navCtx,
            builder: (_) => const HotkeyCaptureDialog(),
          ).then((v) => captured = v),
        );
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
        await tester.pumpAndSettle();

        expect(captured, 'c');
        expect(harness.router.state.uri.path, '/library');
        expect(hotkeyCaptureActive.value, isFalse);

        captured = null;
        unawaited(
          showDialog<String?>(
            context: navCtx,
            builder: (_) => const HotkeyCaptureDialog(),
          ).then((v) => captured = v),
        );
        await tester.pumpAndSettle();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.slash);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.slash);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();

        expect(captured, 'shift+slash');
        expect(hotkeysCheatsheetOpen.value, isFalse);
        expect(hotkeyCaptureActive.value, isFalse);
      },
    );
  });
}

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
