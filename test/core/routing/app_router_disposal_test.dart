import 'dart:async';

import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/core/routing/auth_redirect.dart';
import 'package:enjoy_player/core/routing/auth_router_tick.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/routing/shell_branch_controller.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/sign_in_screen.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const _testProfile = UserProfile(
  id: 'u1',
  email: 'learner@example.com',
  name: 'Learner',
);

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _SwitchableAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();

  void signIn() {
    state = const AsyncData(AuthSignedIn(profile: _testProfile));
  }
}

class _NoSessionPlayerController extends PlayerController {
  @override
  PlaybackSession? build() => null;
}

class _RecordingPlayerController extends PlayerController {
  _RecordingPlayerController(this._session);

  PlaybackSession? _session;
  int _clearCalls = 0;

  int clearCalls() => _clearCalls;

  @override
  PlaybackSession? build() => _session;

  @override
  Future<void> clear({bool keepVideoSurface = false}) async {
    _clearCalls++;
    _session = null;
    state = null;
  }
}

class _SpyVocabularyReviewSession extends VocabularyReviewSession {
  int _clearCalls = 0;

  int clearCalls() => _clearCalls;

  @override
  ReviewSessionState build() => const ReviewSessionState(queue: []);

  @override
  bool hasActiveSession() => true;

  @override
  void clear() {
    _clearCalls++;
  }
}

class _RecordingAnalytics implements Analytics {
  final List<String> screens = [];

  @override
  void capture(String name, {Map<String, Object>? properties}) {}

  @override
  Future<T> flag<T extends Object>({required String key, required T fallback}) {
    return Future<T>.value(fallback);
  }

  @override
  Future<void> flush() async {}

  @override
  void identify(String userId, {Map<String, Object>? userProperties}) {}

  @override
  void reset() {}

  @override
  void screen(String name) => screens.add(name);

  @override
  void setEnabled(bool enabled) {}
}

class _InitStateProbe extends StatefulWidget {
  const _InitStateProbe({required this.callback});

  final void Function(BuildContext context) callback;

  @override
  State<_InitStateProbe> createState() => _InitStateProbeState();
}

class _InitStateProbeState extends State<_InitStateProbe> {
  @override
  void initState() {
    super.initState();
    widget.callback(context);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _ScrollableTab extends StatefulWidget {
  const _ScrollableTab({required this.label});

  final String label;

  @override
  State<_ScrollableTab> createState() => _ScrollableTabState();
}

class _ScrollableTabState extends State<_ScrollableTab> {
  final controller = ScrollController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      key: ValueKey('list-${widget.label}'),
      controller: controller,
      itemCount: 80,
      itemBuilder: (_, index) =>
          SizedBox(height: 50, child: Text('${widget.label}-$index')),
    );
  }
}

class _FakeGoRouterState implements GoRouterState {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ProbeGoRouterState implements GoRouterState {
  _ProbeGoRouterState({required this.uri, required this.pathParameters});

  @override
  final Uri uri;

  @override
  final Map<String, String> pathParameters;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PlaybackSession _testSession() {
  final now = DateTime.utc(2026, 1, 1);
  return PlaybackSession(
    mediaId: 'm1',
    dexieTargetType: 'Audio',
    mediaType: 'audio',
    mediaTitle: 'Sample',
    durationSeconds: 10,
    currentTimeSeconds: 0,
    currentSegmentIndex: 0,
    language: 'en',
    startedAt: now,
    lastActiveAt: now,
  );
}

GoRoute? _findRouteByName(List<RouteBase> routes, String name) {
  for (final route in routes) {
    if (route is GoRoute && route.name == name) return route;
    if (route is StatefulShellRoute) {
      for (final branch in route.branches) {
        final found = _findRouteByName(branch.routes, name);
        if (found != null) return found;
      }
    }
    final nested = _findRouteByName(route.routes, name);
    if (nested != null) return nested;
  }
  return null;
}

GoRoute? _findRouteByPath(List<RouteBase> routes, String path) {
  for (final route in routes) {
    if (route is GoRoute && route.path == path) return route;
    if (route is StatefulShellRoute) {
      for (final branch in route.branches) {
        final found = _findRouteByPath(branch.routes, path);
        if (found != null) return found;
      }
    }
    final nested = _findRouteByPath(route.routes, path);
    if (nested != null) return nested;
  }
  return null;
}

ProviderContainer _createContainer({
  _SpyVocabularyReviewSession? reviewSession,
  Analytics analytics = const NoopAnalytics(),
}) {
  return ProviderContainer(
    overrides: [
      authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
      playerControllerProvider.overrideWith(_NoSessionPlayerController.new),
      analyticsProvider.overrideWithValue(analytics),
      if (reviewSession != null)
        vocabularyReviewSessionProvider.overrideWith(() => reviewSession),
    ],
  );
}

void main() {
  test('appRouterProvider disposes GoRouter on container dispose', () {
    final container = _createContainer();
    final router = container.read(appRouterProvider);
    final authTick = container.read(authRouterTickProvider);

    container.dispose();

    expect(
      () => router.routerDelegate.addListener(() {}),
      throwsA(isA<FlutterError>()),
    );
    expect(() => authTick.addListener(() {}), throwsA(isA<FlutterError>()));
  });

  testWidgets(
    'vocabulary-review onExit reads ProviderScope without listening',
    (tester) async {
      final spy = _SpyVocabularyReviewSession();
      final container = _createContainer(reviewSession: spy);
      addTearDown(container.dispose);

      final router = container.read(appRouterProvider);
      final route = _findRouteByName(
        router.configuration.routes,
        'vocabulary-review',
      );
      expect(route, isNotNull);
      expect(route!.onExit, isNotNull);

      FutureOr<bool>? exited;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: _InitStateProbe(
              callback: (ctx) {
                exited = route.onExit!(ctx, _FakeGoRouterState());
              },
            ),
          ),
        ),
      );

      expect(exited, isTrue);
      expect(spy.clearCalls(), 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shell pages and player page emit stable \$screen names', (
    tester,
  ) async {
    final analytics = _RecordingAnalytics();
    final container = _createContainer(analytics: analytics);
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    final routes = router.configuration.routes;
    final statefulShell = routes
        .whereType<ShellRoute>()
        .single
        .routes
        .whereType<StatefulShellRoute>()
        .single;

    expect(statefulShell.branches, hasLength(4));
    for (final branch in statefulShell.branches) {
      expect(
        branch.observers?.whereType<AnalyticsScreenObserver>(),
        hasLength(1),
      );
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (context) {
              for (final expected in [
                'home',
                'discover',
                'library',
                'profile',
              ]) {
                final route = _findRouteByName(routes, expected);
                expect(route, isNotNull);
                final page = route!.pageBuilder!(
                  context,
                  _ProbeGoRouterState(
                    uri: Uri.parse('/$expected'),
                    pathParameters: const {},
                  ),
                );
                expect(page.name, expected);
              }
              final playerRoute = _findRouteByPath(routes, '/player/:mediaId');
              expect(playerRoute, isNotNull);
              final playerPage = playerRoute!.pageBuilder!(
                context,
                _ProbeGoRouterState(
                  uri: Uri.parse('/player/secret-media-id-123'),
                  pathParameters: const {'mediaId': 'secret-media-id-123'},
                ),
              );
              expect(playerPage.name, 'player');
              expect(playerPage.name, isNot(contains('secret-media-id-123')));
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  });

  testWidgets('StatefulShellRoute preserves tab state and scroll offset', (
    tester,
  ) async {
    final analytics = _RecordingAnalytics();
    final branchController = ShellBranchController();
    final router = GoRouter(
      initialLocation: AppRoutes.home,
      routes: [
        ShellRoute(
          builder: (context, state, child) => Column(
            children: [
              Row(
                children: [
                  TextButton(
                    onPressed: () =>
                        branchController.goToBranch(context, ShellBranch.home),
                    child: const Text('tab-home'),
                  ),
                  TextButton(
                    onPressed: () => branchController.goToBranch(
                      context,
                      ShellBranch.library,
                    ),
                    child: const Text('tab-library'),
                  ),
                ],
              ),
              Expanded(child: child),
            ],
          ),
          routes: [
            StatefulShellRoute.indexedStack(
              builder: (context, state, navigationShell) {
                branchController.attach(navigationShell);
                return navigationShell;
              },
              branches: [
                StatefulShellBranch(
                  observers: [AnalyticsScreenObserver(analytics)],
                  routes: [
                    GoRoute(
                      path: AppRoutes.home,
                      pageBuilder: (_, _) => const NoTransitionPage(
                        name: 'home',
                        child: _ScrollableTab(label: 'home'),
                      ),
                    ),
                  ],
                ),
                StatefulShellBranch(
                  observers: [AnalyticsScreenObserver(analytics)],
                  routes: [
                    GoRoute(
                      path: AppRoutes.discover,
                      pageBuilder: (_, _) => const NoTransitionPage(
                        name: 'discover',
                        child: Text('discover'),
                      ),
                    ),
                  ],
                ),
                StatefulShellBranch(
                  observers: [AnalyticsScreenObserver(analytics)],
                  routes: [
                    GoRoute(
                      path: AppRoutes.library,
                      pageBuilder: (_, _) => const NoTransitionPage(
                        name: 'library',
                        child: _ScrollableTab(label: 'library'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    final homeScroll = tester.widget<ListView>(
      find.byKey(const ValueKey('list-home')),
    );
    homeScroll.controller!.jumpTo(400);
    await tester.pump();
    final homeStateBefore = tester.state(find.byType(_ScrollableTab));

    await tester.tap(find.text('tab-library'));
    await tester.pumpAndSettle();
    expect(analytics.screens, ['home', 'library']);

    await tester.tap(find.text('tab-home'));
    await tester.pumpAndSettle();

    final homeStateAfter = tester.state(find.byType(_ScrollableTab));
    final homeScrollAfter = tester.widget<ListView>(
      find.byKey(const ValueKey('list-home')),
    );
    expect(identical(homeStateBefore, homeStateAfter), isTrue);
    expect(homeScrollAfter.controller!.offset, 400);
  });

  testWidgets(
    'routerDelegate teardown clears live session once and keeps session while overlay route is pushed over player',
    (tester) async {
      final controller = _RecordingPlayerController(_testSession());
      final container = ProviderContainer(
        overrides: [
          playerControllerProvider.overrideWith(() => controller),
          vocabularyReviewSessionProvider.overrideWith(
            _SpyVocabularyReviewSession.new,
          ),
        ],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          ShellRoute(
            builder: (_, _, child) => child,
            routes: [
              GoRoute(path: '/', builder: (_, _) => const Text('home')),
              GoRoute(
                path: '/library',
                builder: (_, _) => const Text('library'),
              ),
              GoRoute(
                path: '/subscription',
                builder: (_, _) => const Text('subscription'),
              ),
              GoRoute(
                path: '/player/:mediaId',
                pageBuilder: (_, _) => const NoTransitionPage(
                  key: ValueKey('player-page'),
                  name: 'player',
                  child: Text('player'),
                ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      var wasOnPlayer = false;
      var teardownEvents = 0;
      void onChange() {
        final onPlayer = routeMatchListHostsPlayer(
          router.routerDelegate.currentConfiguration,
        );
        if (wasOnPlayer && !onPlayer) {
          teardownEvents++;
          unawaited(container.read(playerControllerProvider.notifier).clear());
        }
        wasOnPlayer = onPlayer;
      }

      router.routerDelegate.addListener(onChange);
      addTearDown(() => router.routerDelegate.removeListener(onChange));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      unawaited(router.push('/player/m1'));
      await tester.pumpAndSettle();
      expect(teardownEvents, 0);

      unawaited(router.replace<void>('/player/m2'));
      await tester.pumpAndSettle();
      expect(teardownEvents, 0);

      unawaited(router.push('/subscription'));
      await tester.pumpAndSettle();
      expect(
        routeMatchListHostsPlayer(router.routerDelegate.currentConfiguration),
        isTrue,
      );
      expect(teardownEvents, 0);

      router.pop();
      await tester.pumpAndSettle();
      expect(teardownEvents, 0);

      router.pop();
      await tester.pumpAndSettle();
      expect(teardownEvents, 1);
      expect(controller.clearCalls(), 1);

      router.go('/library');
      await tester.pumpAndSettle();
      expect(teardownEvents, 1);
      expect(controller.clearCalls(), 1);
    },
  );

  testWidgets(
    'SignInScreen preserves ?from= to /sign-in/email and redirects via GoRouter on sign-in',
    (tester) async {
      final authCtrl = _SwitchableAuthCtrl();
      final container = ProviderContainer(
        overrides: [authCtrlProvider.overrideWith(() => authCtrl)],
      );
      addTearDown(container.dispose);

      final authTick = container.read(authRouterTickProvider);
      final router = GoRouter(
        initialLocation: '/sign-in?from=credits',
        refreshListenable: authTick,
        redirect: (_, state) => resolveAuthRedirect(
          matchedLocation: state.matchedLocation,
          uri: state.uri,
          auth: container.read(authCtrlProvider),
        ),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (_, _) => const Text('home-stub'),
          ),
          GoRoute(
            path: AppRoutes.credits,
            builder: (_, _) => const Text('credits-stub'),
          ),
          GoRoute(
            path: AppRoutes.signIn,
            builder: (_, _) => const SignInScreen(),
            routes: [
              GoRoute(
                path: 'email',
                builder: (_, _) => const EmailEntryScreen(),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/sign-in?from=credits');

      await tester.tap(find.text('Continue with Email'));
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), '/sign-in/email?from=credits');

      authCtrl.signIn();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, AppRoutes.credits);
      expect(find.text('credits-stub'), findsOneWidget);
    },
  );

  testWidgets(
    'signed-out mobile user visiting /settings?section=keyboard redirects to sign-in',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final container = _createContainer();
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);

      final router = container.read(appRouterProvider);
      FutureOr<RouteMatchList>? mobileRedirect;
      FutureOr<RouteMatchList>? desktopRedirect;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: _InitStateProbe(
              callback: (ctx) {
                final targetUri = Uri.parse('/settings?section=keyboard');
                mobileRedirect = router.configuration.redirect(
                  ctx,
                  router.configuration.findMatch(targetUri),
                  redirectHistory: <RouteMatchList>[],
                );
                debugDefaultTargetPlatformOverride = TargetPlatform.linux;
                desktopRedirect = router.configuration.redirect(
                  ctx,
                  router.configuration.findMatch(targetUri),
                  redirectHistory: <RouteMatchList>[],
                );
              },
            ),
          ),
        ),
      );

      final mobileUri = (await mobileRedirect)!.uri;
      final desktopUri = (await desktopRedirect)!.uri;
      expect(mobileUri.path, AppRoutes.signIn);
      expect(mobileUri.queryParameters['from'], AppRoutes.settings);
      expect(desktopUri.path, AppRoutes.signIn);
      expect(desktopUri.queryParameters['from'], AppRoutes.settingsKeyboard);
    },
  );
}
