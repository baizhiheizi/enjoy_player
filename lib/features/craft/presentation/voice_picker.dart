/// Voice picker dropdown for the synthesize tool (Azure Neural or OpenAI voices).
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/features/craft/domain/tts_voice_catalog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class VoicePicker extends StatelessWidget {
  const VoicePicker({
    super.key,
    required this.language,
    required this.selectedVoice,
    required this.onChanged,
    this.catalog = const TtsVoiceCatalog.azure(),
  });

  final String language;
  final String? selectedVoice;
  final void Function(String) onChanged;
  final TtsVoiceCatalog catalog;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final t = EnjoyThemeTokens.of(context);
    final baseLang = language.split('-').first.toLowerCase();
    final voices = catalog.voicesForLanguage(baseLang);
    final effectiveVoice =
        selectedVoice != null && voices.any((v) => v.id == selectedVoice)
        ? selectedVoice
        : null;

    return Row(
      children: [
        Icon(EnjoyIcons.speak, size: 18, color: t.brandInk),
        SizedBox(width: t.space8),
        Text(
          l10n.craftVoiceLabel,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(width: t.space12),
        Expanded(
          child: voices.isEmpty
              ? Text(
                  l10n.craftNoVoicesForLanguage,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                )
              : EnjoyDropdownField<String>(
                  value: effectiveVoice,
                  compact: true,
                  hint:
                      catalog.defaultVoiceForLanguage(baseLang)?.label ??
                      l10n.craftVoiceLabel,
                  items: [for (final v in voices) (v.id, v.label)],
                  onChanged: onChanged,
                ),
        ),
      ],
    );
  }
}
