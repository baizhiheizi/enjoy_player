part of 'email_otp_sign_in_flow.dart';

class _EmailStep extends StatefulWidget {
  const _EmailStep({
    super.key,
    required this.controller,
    required this.busy,
    required this.errorText,
    required this.onChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool busy;
  final String? errorText;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;

  @override
  State<_EmailStep> createState() => _EmailStepState();
}

class _EmailStepState extends State<_EmailStep> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final radius = BorderRadius.circular(t.radiusControl);

    return _SignInStepCard(
      title: l10n.authContinueWithEmail,
      prompt: l10n.authEmailPrompt,
      children: [
        EnjoyLabeledField(
          label: l10n.authEmailLabel,
          child: TextField(
            controller: widget.controller,
            focusNode: _focusNode,
            enabled: !widget.busy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.send,
            onChanged: (_) => widget.onChanged(),
            decoration: InputDecoration(
              filled: true,
              fillColor: _focusNode.hasFocus ? t.paper : t.sunk,
              errorText: widget.errorText,
              enabledBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: t.line),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: t.brandInk, width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: t.danger),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: t.danger, width: 2),
              ),
            ),
            onSubmitted: (_) => widget.busy ? null : widget.onSubmit(),
          ),
        ),
        SizedBox(height: t.space24),
        EnjoyButton.brand(
          expand: true,
          onPressed: widget.busy ? null : widget.onSubmit,
          child: widget.busy
              ? const LoadingIcon(size: 20, strokeWidth: 2)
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
    required this.errorMessage,
    required this.onClearError,
    required this.onVerify,
    required this.onChangeEmail,
    required this.onResend,
  });

  final AuthAwaitingOtp otp;
  final GlobalKey<OtpPinFieldState> otpFieldKey;
  final bool busy;
  final String? errorMessage;
  final VoidCallback onClearError;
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
    final tt = Theme.of(context).textTheme;
    final error = widget.errorMessage;
    final hasError = error != null && error.isNotEmpty;

    return _SignInStepCard(
      compactHeader: true,
      title: l10n.authOtpTitle,
      children: [
        Text(
          widget.otp.email,
          key: const ValueKey<String>('otp-target-email'),
          textAlign: TextAlign.center,
          style: tt.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: t.ink2,
          ),
        ),
        SizedBox(height: t.space24),
        OtpPinField(
          key: widget.otpFieldKey,
          autofocus: true,
          enabled: !widget.busy,
          hasError: hasError,
          onChanged: (value) {
            _code.value = value;
            if (value.isNotEmpty && hasError) {
              widget.onClearError();
            }
          },
          onCompleted: widget.busy ? null : widget.onVerify,
        ),
        if (hasError) ...[
          SizedBox(height: t.space8),
          Text(
            error,
            key: const ValueKey<String>('otp-error-text'),
            textAlign: TextAlign.center,
            style: tt.bodySmall?.copyWith(color: t.danger),
          ),
        ],
        SizedBox(height: t.space24),
        ValueListenableBuilder<String>(
          valueListenable: _code,
          builder: (context, code, _) => EnjoyButton.brand(
            expand: true,
            onPressed: (widget.busy || code.length != 6)
                ? null
                : () => widget.onVerify(code),
            child: widget.busy
                ? const LoadingIcon(size: 20, strokeWidth: 2)
                : Text(l10n.authVerifyOtp),
          ),
        ),
        SizedBox(height: t.space12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: t.space8,
          runSpacing: t.space4,
          children: [
            EnjoyButton.ghost(
              size: EnjoyButtonSize.small,
              onPressed: widget.busy ? null : widget.onChangeEmail,
              child: Text(l10n.authChangeEmail),
            ),
            ValueListenableBuilder<int>(
              valueListenable: _resendRemaining,
              builder: (context, remaining, _) => EnjoyButton.ghost(
                size: EnjoyButtonSize.small,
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
          ],
        ),
      ],
    );
  }
}
