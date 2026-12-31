import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_subpage_app_bar.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/sign_in_screen.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/sign_in_flow_scaffold.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

Widget _harness(Widget child, {List<Override> overrides = const []}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: [
      authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
      ...overrides,
    ],
    child: MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorScheme: scheme,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('shows welcome copy on sign-in hub', (tester) async {
    await tester.pumpWidget(_harness(const SignInScreen()));
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.authSignInTitle), findsOneWidget);
    expect(find.text(l10n.authSignInSubtitle), findsOneWidget);
    expect(find.text(l10n.authContinueWithEmail), findsOneWidget);
  });

  testWidgets('does not offer cancel or close escape to home', (tester) async {
    await tester.pumpWidget(_harness(const SignInScreen()));
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.byIcon(EnjoyIcons.close), findsNothing);
    expect(find.text(l10n.authCancel), findsNothing);
  });

  testWidgets(
    'desktop sign-in hides redundant hub logo and EmailEntryScreen keeps brand panel with EnjoyBackButton',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_harness(const SignInScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(SignInBrandPanel), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('sign-in-hub-logo')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('sign-in-other-options')),
          matching: find.byIcon(EnjoyIcons.chevronRightDirectional),
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(_harness(const EmailEntryScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(SignInBrandPanel), findsOneWidget);
      expect(find.byType(EnjoyBackButton), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);

      tester.view.physicalSize = const Size(400, 800);
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.byType(SignInBrandPanel), findsNothing);
      expect(find.byType(EnjoySubpageAppBar), findsOneWidget);
      expect(find.text(l10n.authContinueWithEmail), findsOneWidget);
    },
  );
}
