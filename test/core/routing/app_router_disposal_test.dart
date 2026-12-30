import 'dart:async';

import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/core/routing/auth_router_tick.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _NoSessionPlayerController extends PlayerController {
  @override
  PlaybackSession? build() => null;
}

class _SpyVocabularyReviewSession extends VocabularyReviewSession {
  int clearCalls = 0;

  @override
  ReviewSessionState build() => const ReviewSessionState(queue: []);

  @override
  bool get hasActiveSession => true;

  @override
  void clear() {
    clearCalls++;
  }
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

class _FakeGoRouterState implements GoRouterState {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

GoRoute? _findRouteByName(List<RouteBase> routes, String name) {
  for (final route in routes) {
    if (route is GoRoute && route.name == name) return route;
    final nested = _findRouteByName(route.routes, name);
    if (nested != null) return nested;
  }
  return null;
}

ProviderContainer _createContainer({
  _SpyVocabularyReviewSession? reviewSession,
}) {
  return ProviderContainer(
    overrides: [
      authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
      playerControllerProvider.overrideWith(_NoSessionPlayerController.new),
      analyticsProvider.overrideWithValue(const NoopAnalytics()),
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
      expect(spy.clearCalls, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
