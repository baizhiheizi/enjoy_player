import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// API key field with masked saved state and explicit edit/cancel toggle.
class ByokApiKeyField extends StatefulWidget {
  const ByokApiKeyField({
    super.key,
    required this.controller,
    required this.hasExistingKey,
    required this.labelText,
    this.maskedPreview,
    this.errorText,
    this.onChanged,
  });

  final TextEditingController controller;
  final bool hasExistingKey;
  final String labelText;
  final String? maskedPreview;
  final String? errorText;
  final ValueChanged<String>? onChanged;

  @override
  State<ByokApiKeyField> createState() => _ByokApiKeyFieldState();
}

class _ByokApiKeyFieldState extends State<ByokApiKeyField> {
  bool _showApiKey = false;
  bool _editing = false;

  @override
  void didUpdateWidget(covariant ByokApiKeyField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.hasExistingKey) {
      _editing = true;
    } else if (!oldWidget.hasExistingKey && widget.hasExistingKey) {
      _editing = false;
      widget.controller.clear();
    }
  }

  @override
  void initState() {
    super.initState();
    _editing = !widget.hasExistingKey;
  }

  void _cancelEditing() {
    widget.controller.clear();
    widget.onChanged?.call('');
    setState(() {
      _editing = false;
      _showApiKey = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    if (widget.hasExistingKey && !_editing) {
      final preview =
          widget.maskedPreview ?? l10n.settingsAiProvidersApiKeySavedMask;
      return EnjoyLabeledField(
        label: widget.labelText,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: t.paper,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusControl),
              side: BorderSide(
                color: widget.errorText != null ? t.danger : t.line,
              ),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 6, 4),
              child: Row(
                children: [
                  Icon(EnjoyIcons.lock, size: 16, color: t.ink3),
                  SizedBox(width: t.space8),
                  Expanded(
                    child: Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: enjoyMonoStyle(
                        context,
                        size: 13.5,
                        color: t.ink,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  EnjoyButton.ghost(
                    size: EnjoyButtonSize.small,
                    onPressed: () => setState(() => _editing = true),
                    child: Text(
                      l10n.settingsAiProvidersApiKeyEdit,
                      style: TextStyle(color: t.brandInk),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return EnjoyLabeledField(
      label: widget.labelText,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: widget.controller,
            obscureText: !_showApiKey,
            onChanged: widget.onChanged,
            style: enjoyMonoStyle(context, size: 13.5, color: t.ink),
            decoration: InputDecoration(
              hintText: widget.hasExistingKey
                  ? l10n.settingsAiProvidersApiKeyExistingHint
                  : null,
              errorText: widget.errorText,
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EnjoyIconButton(
                    icon: _showApiKey ? EnjoyIcons.eyeOff : EnjoyIcons.eye,
                    variant: EnjoyButtonVariant.ghost,
                    size: MediaQuery.sizeOf(context).width < t.breakpointCompact
                        ? t.iconButtonSizePhone
                        : 36,
                    tooltip: _showApiKey
                        ? l10n.settingsAiProvidersHideApiKey
                        : l10n.settingsAiProvidersShowApiKey,
                    onPressed: () => setState(() => _showApiKey = !_showApiKey),
                  ),
                  if (widget.hasExistingKey) ...[
                    EnjoyButton.ghost(
                      size: EnjoyButtonSize.small,
                      onPressed: _cancelEditing,
                      child: Text(
                        l10n.settingsAiProvidersCancel,
                        style: tt.labelMedium?.copyWith(color: t.ink2),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                ],
              ),
            ),
            autofillHints: const [AutofillHints.password],
          ),
        ],
      ),
    );
  }
}
