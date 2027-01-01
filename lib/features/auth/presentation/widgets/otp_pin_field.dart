/// Six-digit OTP pin input with paste and auto-complete support.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

final RegExp _nonDigitPattern = RegExp(r'\D');

class OtpPinField extends StatefulWidget {
  const OtpPinField({
    super.key,
    this.length = 6,
    this.onCompleted,
    this.onChanged,
    this.enabled = true,
    this.hasError = false,
    this.autofocus = false,
  });

  final int length;
  final ValueChanged<String>? onCompleted;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool hasError;
  final bool autofocus;

  @override
  State<OtpPinField> createState() => OtpPinFieldState();
}

class OtpPinFieldState extends State<OtpPinField> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void clear() {
    _controller.clear();
    widget.onChanged?.call('');
    if (mounted) setState(() {});
  }

  void _handleChanged(String value) {
    final digits = value.replaceAll(_nonDigitPattern, '');
    if (digits != value) {
      _controller.value = TextEditingValue(
        text: digits,
        selection: TextSelection.collapsed(offset: digits.length),
      );
    }
    widget.onChanged?.call(digits);
    if (digits.length == widget.length) {
      widget.onCompleted?.call(digits);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final code = _controller.text;
    final l10n = AppLocalizations.of(context)!;
    final restBorderColor = widget.hasError ? t.danger : t.line;
    final focusedBorderColor = widget.hasError ? t.danger : t.brandInk;
    final restFill = widget.enabled ? t.sunk : t.sunk.withValues(alpha: 0.55);

    return Semantics(
      label: l10n.authOtpInputSemantics,
      textField: true,
      enabled: widget.enabled,
      child: GestureDetector(
        onTap: widget.enabled ? _focusNode.requestFocus : null,
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cellHorizontalGap = constraints.maxWidth < 360 ? 3.0 : 4.0;
            return Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  children: List.generate(widget.length, (index) {
                    final digit = index < code.length ? code[index] : '';
                    final focused =
                        widget.enabled &&
                        _focusNode.hasFocus &&
                        (index == code.length ||
                            (index == widget.length - 1 &&
                                code.length == widget.length));
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: cellHorizontalGap,
                        ),
                        child: AnimatedContainer(
                          duration: enjoyMotionDuration(
                            context,
                            const Duration(milliseconds: 120),
                          ),
                          height: 54,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: focused ? t.paper : restFill,
                            borderRadius: BorderRadius.circular(
                              t.radiusControl,
                            ),
                            border: Border.all(
                              color: focused
                                  ? focusedBorderColor
                                  : restBorderColor,
                              width: focused ? 2 : 1,
                            ),
                          ),
                          child: Text(
                            digit,
                            style: enjoyMonoStyle(
                              context,
                              size: 24,
                              weight: FontWeight.w600,
                              color: t.ink,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                SizedBox(
                  height: 54,
                  width: constraints.maxWidth,
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      textSelectionTheme: const TextSelectionThemeData(
                        selectionColor: Colors.transparent,
                        selectionHandleColor: Colors.transparent,
                      ),
                    ),
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      enabled: widget.enabled,
                      showCursor: false,
                      cursorColor: Colors.transparent,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: Colors.transparent),
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      textInputAction: TextInputAction.done,
                      maxLength: widget.length,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(widget.length),
                      ],
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        counterText: '',
                        filled: false,
                      ),
                      onChanged: _handleChanged,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
