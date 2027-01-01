part of 'modality_provider_card.dart';

const double _kToggleInlineMinWidth = 520;
const double _kTwoColumnFormMinWidth = 680;

String? _draftByokOrigin({
  required ModalityKind modality,
  required SpeechByokKind speechKind,
  required String baseUrl,
  required String region,
}) {
  if (modality == ModalityKind.llm) {
    return normalizedByokOrigin(baseUrl);
  }
  if (speechKind == SpeechByokKind.azureSpeech) {
    final normalized = region.trim().toLowerCase();
    return normalized.isEmpty ? null : 'azure:$normalized';
  }
  return normalizedByokOrigin(baseUrl);
}

String? _firstByokFieldError(
  AppLocalizations l10n,
  List<ByokValidationError> errors,
  List<ByokValidationError> kinds,
) {
  for (final err in errors) {
    if (kinds.contains(err)) return err.message(l10n);
  }
  return null;
}

class _ModalityCardHeader extends StatelessWidget {
  const _ModalityCardHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.provider,
    required this.busy,
    required this.stacked,
    required this.onProviderChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final AIProvider provider;
  final bool busy;
  final bool stacked;
  final ValueChanged<AIProvider> onProviderChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final toggle = EnjoySegmentedControl<AIProvider>(
      compact: true,
      expand: stacked,
      segments: [
        EnjoySegment(
          value: AIProvider.enjoy,
          label: l10n.settingsAiProvidersEnjoyAi,
        ),
        EnjoySegment(
          value: AIProvider.byok,
          label: l10n.settingsAiProvidersByok,
        ),
      ],
      value: provider,
      onChanged: busy ? null : onProviderChanged,
    );

    final heading = Row(
      children: [
        EnjoyIconTile(icon: icon, tone: EnjoyIconTileTone.brand, size: 36),
        SizedBox(width: t.space12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: tt.titleSmall?.copyWith(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: t.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: tt.bodySmall?.copyWith(color: t.ink3, height: 1.35),
              ),
            ],
          ),
        ),
        if (!stacked) ...[SizedBox(width: t.space12), toggle],
      ],
    );
    if (!stacked) return heading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading,
        SizedBox(height: t.space12),
        toggle,
      ],
    );
  }
}

class _ModalityCardFooter extends StatelessWidget {
  const _ModalityCardFooter({
    required this.byok,
    required this.hasStoredByok,
    required this.saving,
    required this.testing,
    required this.onRemove,
    required this.onTestConnection,
    required this.onSave,
  });

  final bool byok;
  final bool hasStoredByok;
  final bool saving;
  final bool testing;
  final VoidCallback onRemove;
  final VoidCallback? onTestConnection;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final busy = saving || testing;

    final removeAction = hasStoredByok
        ? _RemoveByokButton(
            label: l10n.settingsAiProvidersRemoveByok,
            disabled: busy,
            onPressed: onRemove,
          )
        : null;

    final testAction = onTestConnection != null
        ? EnjoyButton.secondary(
            onPressed: busy ? null : onTestConnection,
            child: testing
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LoadingIcon(size: 14),
                      SizedBox(width: t.space8),
                      Text(l10n.settingsAiProvidersTestConnection),
                    ],
                  )
                : Text(l10n.settingsAiProvidersTestConnection),
          )
        : null;

    final saveAction = EnjoyButton.primary(
      onPressed: busy ? null : onSave,
      child: saving
          ? const LoadingIcon(size: 16)
          : Text(l10n.settingsAiProvidersSave),
    );

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: t.space12,
      runSpacing: t.space8,
      children: [
        if (removeAction != null) removeAction else const SizedBox.shrink(),
        Wrap(
          spacing: t.space8,
          runSpacing: t.space8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [?testAction, saveAction],
        ),
      ],
    );
  }
}

class _RemoveByokButton extends StatelessWidget {
  const _RemoveByokButton({
    required this.label,
    required this.disabled,
    required this.onPressed,
  });

  final String label;
  final bool disabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final fg = disabled ? t.ink3.withValues(alpha: 0.45) : t.danger;
    return EnjoyPressable(
      onTap: disabled ? null : onPressed,
      borderRadius: BorderRadius.circular(t.radiusControl),
      semanticsLabel: label,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: compact ? t.iconButtonSizePhone : t.controlHeight,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: 8),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: tt.labelLarge?.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: enjoyLetterSpacing(context, -0.1),
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
