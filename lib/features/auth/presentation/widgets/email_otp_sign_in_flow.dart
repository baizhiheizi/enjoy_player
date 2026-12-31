/// Unified email entry and OTP verification sign-in flow.
library;

import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_fade_slide_transition.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/otp_resend.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/otp_pin_field.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/sign_in_flow_scaffold.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
  String? _emailError;
  String? _otpError;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _busy = true);
    try {
      await action();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      AppNotice.error(
        context,
        e.message.isNotEmpty ? e.message : l10n.errorGenericLoadFailed,
      );
    } on Object {
      if (!mounted) return;
      AppNotice.error(context, l10n.errorGenericLoadFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendOtp() async {
    final l10n = AppLocalizations.of(context)!;
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _emailError = l10n.authEmailInvalid);
      return;
    }
    if (_emailError != null) setState(() => _emailError = null);
    await _run(() async {
      await ref.read(authCtrlProvider.notifier).sendOtp(email: email);
    });
  }

  Future<void> _verifyOtp(String code) async {
    if (code.length != 6 || _busy) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _otpError = null;
    });
    try {
      await ref.read(authCtrlProvider.notifier).verifyOtp(code: code);
    } on AuthFailure catch (e) {
      if (!mounted) return;
      final message = e.message.isNotEmpty
          ? e.message
          : l10n.errorGenericLoadFailed;
      _otpKey.currentState?.clear();
      setState(() => _otpError = message);
    } on Object {
      if (!mounted) return;
      _otpKey.currentState?.clear();
      setState(() => _otpError = l10n.errorGenericLoadFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeEmail(AuthAwaitingOtp otp) async {
    _emailController.text = otp.email;
    ref.read(authCtrlProvider.notifier).cancelSignIn();
    _otpKey.currentState?.clear();
    if (mounted) {
      setState(() {
        _otpError = null;
        _emailError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final auth = ref.watch(authCtrlProvider);
    final otp = auth.value;
    final showOtp = otp is AuthAwaitingOtp;

    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? t.space16 : t.space32,
              vertical: compact ? t.space20 : t.space32,
            ),
            child: AnimatedSwitcher(
              duration: enjoyMotionDuration(
                context,
                const Duration(milliseconds: 180),
              ),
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
                      errorMessage: _otpError,
                      onClearError: () {
                        if (_otpError != null) setState(() => _otpError = null);
                      },
                      onVerify: _verifyOtp,
                      onChangeEmail: () => _changeEmail(otp),
                      onResend: () =>
                          _run(ref.read(authCtrlProvider.notifier).resendOtp),
                    )
                  : _EmailStep(
                      key: const ValueKey<String>('email-step'),
                      controller: _emailController,
                      busy: _busy,
                      errorText: _emailError,
                      onChanged: () {
                        if (_emailError != null) {
                          setState(() => _emailError = null);
                        }
                      },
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
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;

    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? t.space16 : t.space32,
              vertical: compact ? t.space24 : t.space40,
            ),
            child: _SignInStepCard(
              compactHeader: true,
              title: l10n.authOtpResumeTitle,
              prompt: l10n.authOtpResumeSubtitle(otp.email),
              children: [
                EnjoyButton.brand(
                  expand: true,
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
                  expand: true,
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
