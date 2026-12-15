part of 'email_otp_sign_in_flow.dart';

class _EmailStep extends StatelessWidget {
  const _EmailStep({
    super.key,
    required this.controller,
    required this.busy,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool busy;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;

    return _SignInStepCard(
      title: l10n.authContinueWithEmail,
      prompt: l10n.authEmailPrompt,
      children: [
        TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.send,
          decoration: InputDecoration(
            labelText: l10n.authEmailLabel,
            filled: true,
            fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.45),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(t.radiusMd),
            ),
          ),
          onSubmitted: (_) => busy ? null : onSubmit(),
        ),
        SizedBox(height: t.space24),
        EnjoyButton.brand(
          onPressed: busy ? null : onSubmit,
          child: busy
              ? LoadingIcon(size: 22, strokeWidth: 2, color: cs.onPrimary)
              : Text(l10n.authSendOtp),
        ),
      ],
    );
  }
}

class _OtpStep extends StatefulWidget {
  const _OtpStep({
    super.key,
    required this.otp,
    required this.otpFieldKey,
    required this.busy,
    required this.hasError,
    required this.onVerify,
    required this.onChangeEmail,
    required this.onResend,
  });

  final AuthAwaitingOtp otp;
  final GlobalKey<OtpPinFieldState> otpFieldKey;
  final bool busy;
  final bool hasError;
  final ValueChanged<String> onVerify;
  final VoidCallback onChangeEmail;
  final Future<void> Function() onResend;

  @override
  State<_OtpStep> createState() => _OtpStepState();
}

class _OtpStepState extends State<_OtpStep> {
  Timer? _timer;
  final ValueNotifier<int> _resendRemaining = ValueNotifier<int>(0);
  final ValueNotifier<String> _code = ValueNotifier<String>('');

  @override
  void initState() {
    super.initState();
    _syncResendRemaining();
  }

  @override
  void didUpdateWidget(covariant _OtpStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.otp.startedAt != widget.otp.startedAt ||
        oldWidget.otp.resendAfterSeconds != widget.otp.resendAfterSeconds) {
      _syncResendRemaining();
    }
  }

  void _syncResendRemaining() {
    final next = otpResendSecondsRemaining(
      startedAt: widget.otp.startedAt,
      resendAfterSeconds: widget.otp.resendAfterSeconds,
    );
    _resendRemaining.value = next;
    if (next <= 0) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        _syncResendRemaining();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _resendRemaining.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return _SignInStepCard(
      compactHeader: true,
      title: l10n.authOtpTitle,
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: t.space12,
            vertical: t.space8,
          ),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(t.radiusMd),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              Icon(EnjoyIcons.mail, size: 18, color: cs.onSurfaceVariant),
              SizedBox(width: t.space8),
              Expanded(
                child: Text(
                  widget.otp.email,
                  style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                onPressed: widget.busy ? null : widget.onChangeEmail,
                child: Text(l10n.authChangeEmail),
              ),
            ],
          ),
        ),
        SizedBox(height: t.space24),
        OtpPinField(
          key: widget.otpFieldKey,
          autofocus: true,
          enabled: !widget.busy,
          hasError: widget.hasError,
          onChanged: (value) => _code.value = value,
          onCompleted: widget.busy ? null : widget.onVerify,
        ),
        if (widget.hasError) ...[
          SizedBox(height: t.space8),
          Text(
            l10n.error,
            textAlign: TextAlign.center,
            style: tt.bodySmall?.copyWith(color: cs.error),
          ),
        ],
        SizedBox(height: t.space24),
        ValueListenableBuilder<String>(
          valueListenable: _code,
          builder: (context, code, _) => EnjoyButton.brand(
            onPressed: (widget.busy || code.length != 6)
                ? null
                : () => widget.onVerify(code),
            child: widget.busy
                ? LoadingIcon(size: 22, strokeWidth: 2, color: cs.onPrimary)
                : Text(l10n.authVerifyOtp),
          ),
        ),
        SizedBox(height: t.space12),
        Center(
          child: ValueListenableBuilder<int>(
            valueListenable: _resendRemaining,
            builder: (context, remaining, _) => TextButton(
              onPressed: (widget.busy || remaining > 0)
                  ? null
                  : () => widget.onResend(),
              child: Text(
                remaining > 0
                    ? l10n.authOtpResendIn(remaining)
                    : l10n.authOtpResend,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
