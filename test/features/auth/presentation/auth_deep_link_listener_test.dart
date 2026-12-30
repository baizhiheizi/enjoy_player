import 'dart:async';

import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/auth_deep_link_listener.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _RecordingAuthCtrl extends AuthCtrl {
  final List<Uri> handledUris = [];

  @override
  Future<AuthState> build() async => const AuthSignedOut();

  @override
  Future<void> handleAuthCallbackUri(Uri uri) async {
    handledUris.add(uri);
  }
}

void main() {
  testWidgets(
    'deduplicates matching initial link and immediate stream emission',
    (tester) async {
      final authCtrl = _RecordingAuthCtrl();
      final streamCtrl = StreamController<Uri>();
      addTearDown(streamCtrl.close);
      var currentTime = DateTime.utc(2026, 12, 30, 12);
      final initialUri = Uri.parse(
        'enjoyplayer://auth/callback?state=sample-state',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authCtrlProvider.overrideWith(() => authCtrl)],
          child: MaterialApp(
            home: AuthDeepLinkListener(
              initialLinkLoader: () async => initialUri,
              linkStream: streamCtrl.stream,
              now: () => currentTime,
              child: const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.pump();

      streamCtrl.add(initialUri);
      await tester.pump();

      expect(authCtrl.handledUris, [initialUri]);

      currentTime = currentTime.add(const Duration(seconds: 3));
      streamCtrl.add(initialUri);
      await tester.pump();

      expect(authCtrl.handledUris, [initialUri, initialUri]);
    },
  );

  testWidgets('deduplicates checkout return deep links within dedupe window', (
    tester,
  ) async {
    final goneTargets = <String>[];
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => const SizedBox.shrink()),
        GoRoute(
          path: '/credits',
          builder: (_, _) {
            goneTargets.add('/credits');
            return const SizedBox.shrink();
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    final streamCtrl = StreamController<Uri>();
    addTearDown(streamCtrl.close);
    final returnUri = Uri.parse(
      'enjoyplayer://checkout/return?result=success&kind=credits_package',
    );
    final currentTime = DateTime.utc(2026, 12, 30, 12);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
          appRouterProvider.overrideWithValue(router),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => AuthDeepLinkListener(
            initialLinkLoader: () async => returnUri,
            linkStream: streamCtrl.stream,
            now: () => currentTime,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    streamCtrl.add(returnUri);
    await tester.pumpAndSettle();

    expect(goneTargets, ['/credits']);
  });

  testWidgets('swallows stream errors cleanly', (tester) async {
    final streamCtrl = StreamController<Uri>();
    addTearDown(streamCtrl.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authCtrlProvider.overrideWith(_RecordingAuthCtrl.new)],
        child: MaterialApp(
          home: AuthDeepLinkListener(
            initialLinkLoader: () async =>
                throw MissingPluginException('unsupported'),
            linkStream: streamCtrl.stream,
            child: const Text('ok'),
          ),
        ),
      ),
    );
    streamCtrl.addError(MissingPluginException('unsupported'));
    await tester.pump();

    expect(find.text('ok'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
