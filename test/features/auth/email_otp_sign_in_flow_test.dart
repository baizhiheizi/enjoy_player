import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/email_otp_sign_in_flow.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/otp_pin_field.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _EmailOtpAuthCtrl extends AuthCtrl {
  _EmailOtpAuthCtrl(this._state, {this.verifyError});

  AuthState _state;
  final Object? verifyError;
  int _cancelCount = 0;

  int cancelCount() => _cancelCount;

  @override
  Future<AuthState> build() async => _state;

  void _emit(AuthState next) {
    _state = next;
    state = AsyncData(next);
  }

  @override
  Future<void> sendOtp({required String email}) async {
    _emit(
      AuthAwaitingOtp(
        requestId: 'req-1',
        email: email,
        resendAfterSeconds: 30,
        startedAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> verifyOtp({required String code}) async {
    if (verifyError != null) throw verifyError!;
  }

  @override
  void cancelSignIn() {
    _cancelCount++;
    _emit(const AuthSignedOut());
  }

  @override
  Future<void> resendOtp() async {
    final current = state.value;
    if (current is! AuthAwaitingOtp) return;
    _emit(
      AuthAwaitingOtp(
        requestId: 'req-2',
        email: current.email,
        resendAfterSeconds: 30,
        startedAt: DateTime.now(),
      ),
    );
  }
}

Widget _flowHarness({
  required _EmailOtpAuthCtrl auth,
  List<Override> overrides = const [],
  Widget child = const EmailOtpSignInFlow(),
}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: [authCtrlProvider.overrideWith(() => auth), ...overrides],
    child: MaterialApp(
      theme: ThemeData(
        colorScheme: scheme,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

Column _cardColumnOf(WidgetTester tester, String title) {
  final titleWidget = tester.widget<Text>(find.text(title));
  return tester
      .widgetList<Column>(
        find.ancestor(
          of: find.byWidget(titleWidget),
          matching: find.byType(Column),
        ),
      )
      .firstWhere((c) => c.children.contains(titleWidget));
}

typedef _StepRhythm = ({
  EdgeInsetsGeometry cardPadding,
  MainAxisSize mainAxisSize,
  CrossAxisAlignment crossAxisAlignment,
  double logoHeight,
  double logoToTitleGap,
  TextStyle? titleStyle,
  TextAlign? titleAlign,
});

_StepRhythm _rhythmOf(WidgetTester tester, String title) {
  final column = _cardColumnOf(tester, title);
  final card = tester.widget<EnjoyCard>(
    find.ancestor(of: find.byWidget(column), matching: find.byType(EnjoyCard)),
  );
  final header = column.children[0];
  final titleWidget = column.children[2] as Text;
  return (
    cardPadding: card.padding ?? EdgeInsets.zero,
    mainAxisSize: column.mainAxisSize,
    crossAxisAlignment: column.crossAxisAlignment,
    logoHeight: tester.getSize(find.byWidget(header)).height,
    logoToTitleGap: (column.children[1] as SizedBox).height!,
    titleStyle: titleWidget.style,
    titleAlign: titleWidget.textAlign,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('email step transitions to OTP step on same screen', (
    tester,
  ) async {
    final auth = _EmailOtpAuthCtrl(const AuthSignedOut());
    await tester.pumpWidget(_flowHarness(auth: auth));
    await tester.pumpAndSettle();

    expect(find.text('Send code'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'user@example.com');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();

    expect(find.text('Enter verification code'), findsOneWidget);
    expect(find.text('user@example.com'), findsOneWidget);
    expect(find.text('Change email'), findsOneWidget);
  });

  testWidgets('resend shows countdown while cooling down', (tester) async {
    final auth = _EmailOtpAuthCtrl(
      AuthAwaitingOtp(
        requestId: 'req-1',
        email: 'user@example.com',
        resendAfterSeconds: 30,
        startedAt: DateTime.now(),
      ),
    );
    await tester.pumpWidget(_flowHarness(auth: auth));
    await tester.pumpAndSettle();

    final resendFinder = find.textContaining('Resend in');
    expect(resendFinder, findsOneWidget);
    final resendButton = tester.widget<EnjoyButton>(
      find.ancestor(of: resendFinder, matching: find.byType(EnjoyButton)),
    );
    expect(resendButton.onPressed, isNull);
  });

  testWidgets('resend enabled after cooldown elapsed', (tester) async {
    final auth = _EmailOtpAuthCtrl(
      AuthAwaitingOtp(
        requestId: 'req-1',
        email: 'user@example.com',
        resendAfterSeconds: 30,
        startedAt: DateTime.now().subtract(const Duration(seconds: 45)),
      ),
    );
    await tester.pumpWidget(_flowHarness(auth: auth));
    await tester.pumpAndSettle();

    final enabledResend = find.text('Resend code');
    expect(enabledResend, findsOneWidget);
    expect(
      tester
          .widget<EnjoyButton>(
            find.ancestor(
              of: enabledResend,
              matching: find.byType(EnjoyButton),
            ),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('change email returns to email step and cancels OTP session', (
    tester,
  ) async {
    final auth = _EmailOtpAuthCtrl(
      AuthAwaitingOtp(
        requestId: 'req-1',
        email: 'user@example.com',
        resendAfterSeconds: 30,
        startedAt: DateTime.now(),
      ),
    );
    await tester.pumpWidget(_flowHarness(auth: auth));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Change email'));
    await tester.pumpAndSettle();

    expect(find.text('Send code'), findsOneWidget);
    expect(auth.cancelCount(), 1);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'user@example.com',
    );
  });

  group('sign-in step card rhythm', () {
    AppLocalizations l10nOf(WidgetTester tester) =>
        AppLocalizations.of(tester.element(find.byType(EmailOtpSignInFlow)))!;

    testWidgets('email and OTP steps render through one card scaffold', (
      tester,
    ) async {
      final auth = _EmailOtpAuthCtrl(const AuthSignedOut());
      await tester.pumpWidget(_flowHarness(auth: auth));
      await tester.pumpAndSettle();
      final l10n = l10nOf(tester);
      final context = tester.element(find.byType(EmailOtpSignInFlow));
      final t = EnjoyThemeTokens.of(context);

      final emailColumn = _cardColumnOf(tester, l10n.authContinueWithEmail);
      expect(
        find.descendant(
          of: find.byWidget(emailColumn.children[0]),
          matching: find.byType(SvgPicture),
        ),
        findsOneWidget,
      );
      final email = _rhythmOf(tester, l10n.authContinueWithEmail);

      await auth.sendOtp(email: 'user@example.com');
      await tester.pumpAndSettle();
      final otpColumn = _cardColumnOf(tester, l10n.authOtpTitle);
      expect(
        find.descendant(
          of: find.byWidget(otpColumn.children[0]),
          matching: find.byType(SvgPicture),
        ),
        findsOneWidget,
      );
      final otp = _rhythmOf(tester, l10n.authOtpTitle);

      expect(email.cardPadding, EdgeInsets.all(t.space24));
      expect(email.mainAxisSize, MainAxisSize.min);
      expect(email.crossAxisAlignment, CrossAxisAlignment.stretch);
      expect(email.logoToTitleGap, t.space24);
      expect(
        email.titleStyle?.fontSize,
        Theme.of(context).textTheme.titleLarge?.fontSize,
      );
      expect(email.titleStyle?.fontWeight, FontWeight.w600);
      expect(email.titleAlign, TextAlign.center);

      expect(otp.cardPadding, email.cardPadding);
      expect(otp.mainAxisSize, email.mainAxisSize);
      expect(otp.crossAxisAlignment, email.crossAxisAlignment);
      expect(otp.logoToTitleGap, email.logoToTitleGap);
      expect(otp.titleStyle, email.titleStyle);
      expect(otp.titleAlign, email.titleAlign);
      expect(otp.logoHeight, lessThan(email.logoHeight));
    });

    testWidgets('OTP resume pane reuses the compact OTP step scaffold', (
      tester,
    ) async {
      final auth = _EmailOtpAuthCtrl(const AuthSignedOut());
      final otpState = AuthAwaitingOtp(
        requestId: 'req-1',
        email: 'user@example.com',
        resendAfterSeconds: 30,
        startedAt: DateTime.now(),
      );
      await tester.pumpWidget(_flowHarness(auth: auth));
      await tester.pumpAndSettle();
      await auth.sendOtp(email: 'user@example.com');
      await tester.pumpAndSettle();
      final l10n = l10nOf(tester);
      final otp = _rhythmOf(tester, l10n.authOtpTitle);

      await tester.pumpWidget(
        _flowHarness(
          auth: auth,
          child: OtpResumePane(otp: otpState),
        ),
      );
      await tester.pumpAndSettle();
      final resume = _rhythmOf(tester, l10n.authOtpResumeTitle);

      expect(resume.cardPadding, otp.cardPadding);
      expect(resume.crossAxisAlignment, otp.crossAxisAlignment);
      expect(resume.logoToTitleGap, otp.logoToTitleGap);
      expect(resume.titleStyle, otp.titleStyle);
      expect(resume.titleAlign, otp.titleAlign);
      expect(resume.logoHeight, otp.logoHeight);
    });

    testWidgets(
      'OTP displays real error message, clears on first keystroke, and drops EnjoyCard on 360px phone',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final auth = _EmailOtpAuthCtrl(
          AuthAwaitingOtp(
            requestId: 'req-1',
            email: 'alex.chen.long.address@example.com',
            resendAfterSeconds: 30,
            startedAt: DateTime.now(),
          ),
          verifyError: const AuthFailure('Invalid verification code'),
        );
        await tester.pumpWidget(_flowHarness(auth: auth));
        await tester.pumpAndSettle();

        expect(find.byType(EnjoyCard), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('otp-target-email')),
          findsOneWidget,
        );
        final firstCell = tester.getSize(
          find
              .descendant(
                of: find.byType(OtpPinField),
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        expect(firstCell.width, greaterThanOrEqualTo(44));

        await tester.enterText(find.byType(TextField), '123456');
        await tester.pumpAndSettle();
        expect(find.text('Invalid verification code'), findsOneWidget);

        await tester.enterText(find.byType(TextField), '9');
        await tester.pump();
        expect(find.text('Invalid verification code'), findsNothing);
      },
    );
  });
}
