/// Unified email entry and OTP verification sign-in flow.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_fade_slide_transition.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/otp_resend.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/otp_pin_field.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

part 'email_otp_steps.dart';
part 'sign_in_step_card.dart';

class EmailOtpSignInFlow extends ConsumerStatefulWidget {
  const EmailOtpSignInFlow({super.key});

  @override
  ConsumerState<EmailOtpSignInFlow> createState() => _EmailOtpSignInFlowState();
}

class _EmailOtpSignInFlowState extends ConsumerState<EmailOtpSignInFlow> {
  final _emailController = TextEditingController();
  final _otpKey = GlobalKey<OtpPinFieldState>();
  bool _busy = false;
  bool _otpHasError = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      AppNotice.error(context, e.message);
    } catch (e) {
      if (!mounted) return;
      AppNotice.error(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendOtp() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      AppNotice.error(context, AppLocalizations.of(context)!.authEmailInvalid);
      return;
    }
    await _run(() async {
      await ref.read(authCtrlProvider.notifier).sendOtp(email: email);
    });
  }

  Future<void> _verifyOtp(String code) async {
    if (code.length != 6 || _busy) return;
    setState(() {
      _busy = true;
      _otpHasError = false;
    });
    try {
      await ref.read(authCtrlProvider.notifier).verifyOtp(code: code);
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() => _otpHasError = true);
      _otpKey.currentState?.clear();
      AppNotice.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeEmail(AuthAwaitingOtp otp) async {
    _emailController.text = otp.email;
    ref.read(authCtrlProvider.notifier).cancelSignIn();
    _otpKey.currentState?.clear();
    if (mounted) setState(() => _otpHasError = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authCtrlProvider);
    final otp = auth.value;
    final showOtp = otp is AuthAwaitingOtp;

    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: EnjoyThemeTokens.of(context).modalMaxWidth,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: EnjoyThemeTokens.of(context).space32,
              vertical: EnjoyThemeTokens.of(context).space32,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => enjoyFadeSlideTransition(
                animation,
                child,
                begin: const Offset(0, 0.02),
              ),
              child: showOtp
                  ? _OtpStep(
                      key: const ValueKey<String>('otp-step'),
                      otp: otp,
                      otpFieldKey: _otpKey,
                      busy: _busy,
                      hasError: _otpHasError,
                      onVerify: _verifyOtp,
                      onChangeEmail: () => _changeEmail(otp),
                      onResend: () =>
                          _run(ref.read(authCtrlProvider.notifier).resendOtp),
                    )
                  : _EmailStep(
                      key: const ValueKey<String>('email-step'),
                      controller: _emailController,
                      busy: _busy,
                      onSubmit: _sendOtp,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class OtpResumePane extends ConsumerWidget {
  const OtpResumePane({required this.otp, super.key});

  final AuthAwaitingOtp otp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);

    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: EnjoyThemeTokens.of(context).modalMaxWidth,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: t.space32,
              vertical: t.space40,
            ),
            child: _SignInStepCard(
              compactHeader: true,
              title: l10n.authOtpResumeTitle,
              prompt: l10n.authOtpResumeSubtitle(otp.email),
              children: [
                EnjoyButton.brand(
                  onPressed: () {
                    final from = GoRouterState.of(context)
                        .uri
                        .queryParameters['from'];
                    unawaited(
                      context.push(AppRoutes.signInEmailWithFrom(from)),
                    );
                  },
                  child: Text(l10n.authOtpResumeAction),
                ),
                SizedBox(height: t.space8),
                EnjoyButton.ghost(
                  onPressed: () =>
                      ref.read(authCtrlProvider.notifier).cancelSignIn(),
                  child: Text(l10n.authCancel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
