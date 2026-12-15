import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/player/player_surface_overlay_coordinator.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/app_background.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/root_shell.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_surface_host.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _NullPlayerController extends PlayerController {
  @override
  PlaybackSession? build() => null;
}

class _FakeVocabSession extends VocabularyReviewSession {
  @override
  ReviewSessionState build() => const ReviewSessionState(queue: []);
}

GoRouter _router({required String initial}) {
  return GoRouter(
    initialLocation: initial,
    routes: [
      ShellRoute(
        builder: (context, state, child) => RootShell(child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('home-page')),
          ),
          GoRoute(
            path: '/youtube/login',
            builder: (_, _) => const Scaffold(body: Text('youtube-login-page')),
          ),
          GoRoute(
            path: '/subscription',
            builder: (_, _) => const Scaffold(body: Text('subscription-page')),
          ),
          GoRoute(
            path: '/credits',
            builder: (_, _) => const Scaffold(body: Text('credits-page')),
          ),
          GoRoute(
            path: '/vocabulary/review',
            builder: (_, _) =>
                const Scaffold(body: Text('vocabulary-review-page')),
          ),
          GoRoute(
            path: '/player/:mediaId',
            builder: (_, _) => const Scaffold(body: Text('player-page')),
            routes: [
              GoRoute(
                path: 'edit-transcript',
                builder: (_, _) =>
                    const Scaffold(body: Text('transcript-editor-page')),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

List<Override> _overrides(AppDatabase db) {
  return [
    appDatabaseProvider.overrideWithValue(db),
    deviceGlobalAppDatabaseProvider.overrideWithValue(db),
    syncCtrlProvider.overrideWithValue(0),
    discoverFeedRefreshSchedulerProvider.overrideWithValue(0),
    updateAvailableBadgeProvider.overrideWithValue(false),
    subscriptionStatusProvider.overrideWith(
      (ref) async => const SubscriptionStatus(
        subscriptionActive: false,
        subscriptionTier: SubscriptionTier.free,
      ),
    ),
    vocabularyReviewSessionProvider.overrideWith(_FakeVocabSession.new),
    playerControllerProvider.overrideWith(_NullPlayerController.new),
  ];
}

Future<({ProviderContainer container, GoRouter router})> _pumpWithRouter(
  WidgetTester tester, {
  required String initial,
  required AppDatabase db,
}) async {
  final router = _router(initial: initial);
  addTearDown(router.dispose);
  await tester.binding.setSurfaceSize(const Size(400, 900));
  addTearDown(() => tester.view.resetPhysicalSize());

  final container = ProviderContainer(overrides: _overrides(db));
  addTearDown(container.dispose);

  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: ThemeData(
          colorScheme: scheme,
          extensions: [EnjoyThemeTokens.build(scheme)],
        ),
        locale: const Locale('en', 'US'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return (container: container, router: router);
}

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required String initial,
  required AppDatabase db,
}) async {
  final pumped = await _pumpWithRouter(tester, initial: initial, db: db);
  return pumped.container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('overlay open/close does not rebuild RootShell', (tester) async {
    final container = await _pump(tester, initial: '/', db: db);

    final shellBefore = tester.widget<AppBackground>(
      find.byType(AppBackground),
    );
    final hostBefore = tester.widget<PlayerSurfaceHost>(
      find.byType(PlayerSurfaceHost),
    );

    final token = container
        .read(playerSurfaceOverlayCoordinatorProvider.notifier)
        .acquire('notice');
    await tester.pump();
    await tester.pump();

    expect(
      tester.widget<AppBackground>(find.byType(AppBackground)),
      same(shellBefore),
      reason:
          'Acquiring an overlay token rebuilt RootShell; the park decision '
          'belongs to PlayerSurfaceHost alone (issue #663)',
    );
    expect(
      tester.widget<PlayerSurfaceHost>(find.byType(PlayerSurfaceHost)),
      same(hostBefore),
    );

    container
        .read(playerSurfaceOverlayCoordinatorProvider.notifier)
        .release(token);
    await tester.pump();
    await tester.pump();

    expect(
      tester.widget<AppBackground>(find.byType(AppBackground)),
      same(shellBefore),
    );
  });

  group('routeHostsPlayerSurface', () {
    test('returns true only for player and vocabulary review routes', () {
      expect(routeHostsPlayerSurface(Uri.parse('/player/m1')), isTrue);
      expect(routeHostsPlayerSurface(Uri.parse('/player/m1?t=12')), isTrue);
      expect(routeHostsPlayerSurface(Uri.parse('/vocabulary/review')), isTrue);
      expect(
        routeHostsPlayerSurface(Uri.parse('/vocabulary/review?deck=en')),
        isTrue,
      );
    });

    test('returns false for all other routes', () {
      for (final path in [
        '/',
        '/subscription',
        '/credits',
        '/youtube/login',
        '/player/m1/edit-transcript',
        '/player/',
        '/vocabulary',
        '/vocabulary/review/summary',
        '/settings/keyboard',
      ]) {
        expect(
          routeHostsPlayerSurface(Uri.parse(path)),
          isFalse,
          reason: '$path should park PlayerSurfaceHost',
        );
      }
    });
  });

  testWidgets('shell parks the surface on non-surface routes only', (
    tester,
  ) async {
    for (final path in ['/player/m1', '/vocabulary/review']) {
      await _pump(tester, initial: path, db: db);
      expect(
        tester
            .widget<PlayerSurfaceHost>(find.byType(PlayerSurfaceHost))
            .forcePark,
        isFalse,
        reason: '$path hosts a PlayerSurfaceTarget',
      );
    }

    for (final path in [
      '/',
      '/youtube/login',
      '/player/m1/edit-transcript',
      '/subscription',
      '/credits',
    ]) {
      await _pump(tester, initial: path, db: db);
      expect(
        tester
            .widget<PlayerSurfaceHost>(find.byType(PlayerSurfaceHost))
            .forcePark,
        isTrue,
        reason: '$path must park PlayerSurfaceHost',
      );
    }
  });

  testWidgets(
    'pushing subscription and credits over player parks and restores surface',
    (tester) async {
      final pumped = await _pumpWithRouter(
        tester,
        initial: '/player/m1',
        db: db,
      );
      expect(find.text('player-page'), findsOneWidget);
      expect(
        tester
            .widget<PlayerSurfaceHost>(find.byType(PlayerSurfaceHost))
            .forcePark,
        isFalse,
      );

      unawaited(pumped.router.push('/subscription'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('subscription-page'), findsOneWidget);
      expect(
        tester
            .widget<PlayerSurfaceHost>(find.byType(PlayerSurfaceHost))
            .forcePark,
        isTrue,
      );

      unawaited(pumped.router.push('/credits'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('credits-page'), findsOneWidget);
      expect(
        tester
            .widget<PlayerSurfaceHost>(find.byType(PlayerSurfaceHost))
            .forcePark,
        isTrue,
      );

      pumped.router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('subscription-page'), findsOneWidget);
      expect(
        tester
            .widget<PlayerSurfaceHost>(find.byType(PlayerSurfaceHost))
            .forcePark,
        isTrue,
      );

      pumped.router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('player-page'), findsOneWidget);
      expect(
        tester
            .widget<PlayerSurfaceHost>(find.byType(PlayerSurfaceHost))
            .forcePark,
        isFalse,
      );
    },
  );
}
