part of 'modality_provider_card.dart';

class _ModalityCardHeader extends StatelessWidget {
  const _ModalityCardHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.provider,
    required this.saving,
    required this.onProviderChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final AIProvider provider;
  final bool saving;
  final ValueChanged<AIProvider> onProviderChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final toggle = EnjoySegmentedControl<AIProvider>(
      compact: true,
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
      onChanged: saving ? null : onProviderChanged,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < _kToggleInlineMinWidth;
        final heading = Row(
          children: [
            EnjoyIconTile(icon: icon, size: 36),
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading,
            SizedBox(height: t.space12),
            toggle,
          ],
        );
      },
    );
  }
}

class _ModalityCardFooter extends StatelessWidget {
  const _ModalityCardFooter({
    required this.byok,
    required this.hasStoredByok,
    required this.saving,
    required this.onRemove,
    required this.onSave,
  });

  final bool byok;
  final bool hasStoredByok;
  final bool saving;
  final VoidCallback onRemove;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return Row(
      children: [
        if (byok) ...[
          Icon(EnjoyIcons.lock, size: 16, color: t.ink3),
          SizedBox(width: t.space8),
        ],
        Expanded(
          child: byok
              ? Text(
                  l10n.settingsAiProvidersPrivacyNotice,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodySmall?.copyWith(color: t.ink3, height: 1.3),
                )
              : const SizedBox.shrink(),
        ),
        if (hasStoredByok) ...[
          SizedBox(width: t.space12),
          EnjoyButton.ghost(
            onPressed: saving ? null : onRemove,
            child: Text(l10n.settingsAiProvidersRemoveByok),
          ),
        ],
        SizedBox(width: t.space8),
        EnjoyButton.brand(
          onPressed: saving ? null : onSave,
          child: saving
              ? const LoadingIcon(size: 18)
              : Text(l10n.settingsAiProvidersSave),
        ),
      ],
    );
  }
}
