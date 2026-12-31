import 'package:enjoy_player/core/routing/not_found_screen.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

GoRouter _router({String initialLocation = '/missing'}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('home')),
      ),
    ],
    errorBuilder: (context, state) => NotFoundScreen(uri: state.uri),
  );
}

Widget _harness({GoRouter? router}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return MaterialApp.router(
    theme: ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      extensions: [EnjoyThemeTokens.build(scheme)],
    ),
    locale: const Locale('en', 'US'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    routerConfig: router ?? _router(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders the not-found copy and the back-home button', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    expect(find.byType(EnjoyLogoMark), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byType(EnjoyLogoMark),
        matching: find.byType(ExcludeSemantics),
      ),
      findsWidgets,
    );
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.text('Page not found'), findsOneWidget);
    expect(find.textContaining('/missing'), findsOneWidget);
    expect(find.text('Back to home'), findsOneWidget);
    expect(find.text('Back'), findsNothing);
  });

  testWidgets(
    'sanitizes query parameters and fragments from the displayed path',
    (tester) async {
      await tester.pumpWidget(
        _harness(
          router: _router(initialLocation: '/secret/path?token=abc123#frag'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('/secret/path'), findsOneWidget);
      expect(find.textContaining('token'), findsNothing);
      expect(find.textContaining('abc123'), findsNothing);
      expect(find.textContaining('frag'), findsNothing);
    },
  );

  testWidgets(
    'scales title to 32px on narrow viewports and scrolls without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 260);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_harness());
      await tester.pumpAndSettle();

      final title = tester.widget<Text>(find.text('Page not found'));
      expect(title.style?.fontSize, 32);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shows a secondary Back button when the navigator can pop', (
    tester,
  ) async {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: scheme,
          useMaterial3: true,
          extensions: [EnjoyThemeTokens.build(scheme)],
        ),
        locale: const Locale('en', 'US'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        NotFoundScreen(uri: Uri.parse('/deep?secret=1')),
                  ),
                );
              },
              child: const Text('push-missing'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('push-missing'));
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();

    expect(find.text('push-missing'), findsOneWidget);
    expect(find.text('Page not found'), findsNothing);
  });

  testWidgets('tapping the back-home button routes to "/"', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    expect(find.text('Page not found'), findsOneWidget);

    await tester.tap(find.text('Back to home'));
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
    expect(find.text('Page not found'), findsNothing);
  });
}
