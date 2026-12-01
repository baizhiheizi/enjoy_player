/// Style picker dropdown for the translate tool.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/features/craft/domain/translation_style.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class StylePicker extends StatelessWidget {
  const StylePicker({super.key, required this.value, required this.onChanged});

  final TranslationStyle value;
  final void Function(TranslationStyle) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final t = EnjoyThemeTokens.of(context);
    return Row(
      children: [
        Icon(EnjoyIcons.sparkleFill, size: 18, color: t.brandInk),
        SizedBox(width: t.space8),
        Text(
          l10n.craftStyleLabel,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(width: t.space12),
        Expanded(
          child: EnjoyDropdownField<TranslationStyle>(
            value: value,
            compact: true,
            items: [
              for (final style in TranslationStyle.values)
                (style, _label(l10n, style)),
            ],
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  String _label(AppLocalizations l10n, TranslationStyle style) {
    return switch (style) {
      TranslationStyle.auto => l10n.craftStyleAuto,
      TranslationStyle.literal => l10n.craftStyleLiteral,
      TranslationStyle.natural => l10n.craftStyleNatural,
      TranslationStyle.casual => l10n.craftStyleCasual,
      TranslationStyle.formal => l10n.craftStyleFormal,
      TranslationStyle.simplified => l10n.craftStyleSimplified,
      TranslationStyle.detailed => l10n.craftStyleDetailed,
      TranslationStyle.custom => l10n.craftStyleCustom,
    };
  }
}
