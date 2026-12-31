import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_banner.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/app_localizations_en.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrap(Widget child, {GoRouter? router}) {
    if (router == null) {
      return MaterialApp(
        theme: buildAppTheme(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(body: child),
      );
    }
    return MaterialApp.router(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      routerConfig: router,
    );
  }

  testWidgets('CraftInlineFailure shows the credits CTA and no Retry', (
    tester,
  ) async {
    final l10n = AppLocalizationsEn();
    await tester.pumpWidget(
      wrap(
        CraftInlineFailure(
          failure: const CraftCreditsFailure(
            CreditsFailure(
              'HTTP 402',
              requiredCredits: 1500,
              usedCredits: 0,
              limitCredits: 1000,
            ),
          ),
          l10n: l10n,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('1500'), findsOneWidget);
    expect(find.text('HTTP 402'), findsNothing);
    expect(find.text('Retry'), findsNothing);
    expect(find.text(l10n.subscriptionViewPlansAndPackages), findsOneWidget);
  });

  testWidgets('CraftInlineFailure renders no action for a retry failure', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        CraftInlineFailure(
          failure: const CraftTranslateFailure(),
          l10n: AppLocalizationsEn(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        "We couldn't translate the text. Try again or switch to "
        'Speak directly.',
      ),
      findsOneWidget,
    );
    expect(find.byType(EnjoyButton), findsNothing);
  });

  testWidgets('CraftInlineFailure routes to /sign-in for signIn failure', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: CraftInlineFailure(
              failure: const CraftSignInRequiredFailure(),
              l10n: AppLocalizationsEn(),
            ),
          ),
        ),
        GoRoute(
          path: '/sign-in',
          builder: (_, _) => const Scaffold(body: Text('sign-in destination')),
        ),
      ],
    );

    await tester.pumpWidget(wrap(const SizedBox.shrink(), router: router));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to use Craft'), findsOneWidget);

    await tester.tap(find.widgetWithText(EnjoyButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('sign-in destination'), findsOneWidget);
  });

  testWidgets(
    'CraftFailureBanner uses neutral sunk surface for recoverable states and errorContainer only for faults',
    (tester) async {
      final l10n = AppLocalizationsEn();
      final recoverable = <CraftFailure>[
        const CraftCreditsFailure(
          CreditsFailure(
            'HTTP 402',
            requiredCredits: 1500,
            usedCredits: 0,
            limitCredits: 1000,
          ),
        ),
        const CraftProRequiredFailure(),
        const CraftSignInRequiredFailure(),
      ];

      for (final failure in recoverable) {
        expect(isCraftFaultFailure(failure), isFalse);
        await tester.pumpWidget(
          wrap(
            CraftFailureBanner(failure: failure, l10n: l10n, onDismiss: () {}),
          ),
        );
        await tester.pumpAndSettle();

        final ctx = tester.element(find.byType(CraftFailureBanner));
        final t = EnjoyThemeTokens.of(ctx);
        final card = tester.widget<EnjoyCard>(find.byType(EnjoyCard));
        expect(card.color, t.sunk);
        final messageText = tester.widget<Text>(
          find
              .descendant(
                of: find.byType(CraftInlineFailure),
                matching: find.byType(Text),
              )
              .first,
        );
        expect(messageText.style?.color, t.ink2);
      }

      const fault = CraftTranslateFailure();
      expect(isCraftFaultFailure(fault), isTrue);
      await tester.pumpWidget(
        wrap(CraftFailureBanner(failure: fault, l10n: l10n, onDismiss: () {})),
      );
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(CraftFailureBanner));
      final t = EnjoyThemeTokens.of(ctx);
      final cs = Theme.of(ctx).colorScheme;
      final card = tester.widget<EnjoyCard>(find.byType(EnjoyCard));
      expect(card.color, cs.errorContainer);
      final messageText = tester.widget<Text>(
        find
            .descendant(
              of: find.byType(CraftInlineFailure),
              matching: find.byType(Text),
            )
            .first,
      );
      expect(messageText.style?.color, t.danger);
    },
  );
}
