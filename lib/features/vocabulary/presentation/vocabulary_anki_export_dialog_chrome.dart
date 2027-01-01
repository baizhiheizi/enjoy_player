part of 'vocabulary_anki_export_dialog.dart';

class _AnkiExportHeader extends StatelessWidget {
  const _AnkiExportHeader({
    required this.isSheet,
    required this.exporting,
    required this.onClose,
  });

  final bool isSheet;
  final bool exporting;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final theme = Theme.of(context);
    final tt = theme.textTheme;
    final titleRow = Row(
      children: [
        Flexible(
          child: Text(
            l10n.vocabularyExportDialogTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: isSheet
                ? tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)
                : (theme.dialogTheme.titleTextStyle ?? tt.titleLarge),
          ),
        ),
        const SizedBox(width: 8),
        EnjoyTierBadge(
          label: l10n.vocabularyProBadge,
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        ),
      ],
    );

    if (isSheet) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PaddedSheetDragHandle(),
          Padding(
            padding: EdgeInsets.fromLTRB(
              t.space20,
              t.space4,
              t.space20,
              t.space12,
            ),
            child: titleRow,
          ),
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(t.space20, t.space20, t.space12, t.space12),
      child: Row(
        children: [
          Expanded(child: titleRow),
          EnjoyIconButton(
            icon: EnjoyIcons.close,
            variant: EnjoyButtonVariant.ghost,
            size: 36,
            tooltip: l10n.lookupClose,
            onPressed: exporting ? null : onClose,
          ),
        ],
      ),
    );
  }
}

class _AnkiExportSearchField extends StatelessWidget {
  const _AnkiExportSearchField({
    required this.controller,
    required this.isSheet,
    required this.exporting,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool isSheet;
  final bool exporting;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final clearSize = isSheet ? t.iconButtonSizePhone : 36.0;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.isNotEmpty;
        return TextField(
          controller: controller,
          enabled: !exporting,
          maxLines: 1,
          decoration: InputDecoration(
            hintText: l10n.vocabularySearchPlaceholder,
            prefixIcon: Icon(EnjoyIcons.search, size: 16, color: t.ink3),
            prefixIconConstraints: const BoxConstraints(minWidth: 36),
            suffixIcon: hasText
                ? EnjoyIconButton(
                    key: const ValueKey('anki-export-search-clear'),
                    icon: EnjoyIcons.close,
                    variant: EnjoyButtonVariant.ghost,
                    size: clearSize,
                    tooltip: l10n.librarySearchClear,
                    onPressed: exporting ? null : onClear,
                  )
                : null,
            suffixIconConstraints: hasText
                ? BoxConstraints.tightFor(width: clearSize, height: clearSize)
                : null,
            isDense: true,
          ),
          onChanged: onChanged,
        );
      },
    );
  }
}

class _AnkiExportFooter extends StatelessWidget {
  const _AnkiExportFooter({
    required this.isSheet,
    required this.isPaid,
    required this.exporting,
    required this.canExport,
    required this.onCancel,
    required this.onExport,
    required this.onUpgrade,
  });

  final bool isSheet;
  final bool isPaid;
  final bool exporting;
  final bool canExport;
  final VoidCallback onCancel;
  final VoidCallback onExport;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(t.space20, t.space12, t.space20, t.space20),
      child: Row(
        mainAxisAlignment: isSheet
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.end,
        children: [
          Flexible(
            child: EnjoyButton.secondary(
              onPressed: exporting ? null : onCancel,
              child: Text(
                l10n.vocabularyCancel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(width: t.space8),
          Flexible(
            child: EnjoyButton.brand(
              onPressed: isPaid ? (canExport ? onExport : null) : onUpgrade,
              child: Text(
                isPaid ? l10n.vocabularyExport : l10n.vocabularyUpgradeToPro,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
