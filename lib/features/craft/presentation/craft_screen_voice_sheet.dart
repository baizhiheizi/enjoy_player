/// Unified language and voice picker sheet for the Craft screen.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

typedef CraftLanguageVoicePick = ({String? language, CraftVoiceSpec? voice});

Future<CraftLanguageVoicePick?> showCraftLanguageVoiceSheet({
  required BuildContext context,
  required String targetLanguage,
  required List<CraftVoiceSpec> voices,
  required CraftVoiceSpec? activeVoice,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final choices = focusLanguageChoices(l10n);
  return showEnjoySheet<CraftLanguageVoicePick>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final t = EnjoyThemeTokens.of(sheetCtx);
      final tt = Theme.of(sheetCtx).textTheme;
      final bottomPad = MediaQuery.paddingOf(sheetCtx).bottom + t.space20;
      return SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.78,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(t.space16, 0, t.space16, bottomPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const PaddedSheetDragHandle(),
                SizedBox(height: t.space8),
                Text(
                  l10n.craftLanguageAndVoiceTitle,
                  style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                SizedBox(height: t.space16),
                Text(
                  l10n.craftTargetLanguageLabel,
                  style: tt.labelSmall?.copyWith(
                    color: t.ink3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: t.space8),
                Wrap(
                  spacing: t.space8,
                  runSpacing: t.space8,
                  children: [
                    for (final choice in choices)
                      _LanguageChip(
                        label: choice.label,
                        selected: choice.value == targetLanguage,
                        onTap: () => Navigator.of(
                          sheetCtx,
                        ).pop((language: choice.value, voice: null)),
                      ),
                  ],
                ),
                SizedBox(height: t.space20),
                Text(
                  l10n.craftVoicePickerTitle,
                  style: tt.labelSmall?.copyWith(
                    color: t.ink3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: t.space8),
                for (final voice in voices) ...[
                  _VoiceOptionRow(
                    voice: voice,
                    selected: voice.id == activeVoice?.id,
                    onTap: () => Navigator.of(
                      sheetCtx,
                    ).pop((language: null, voice: voice)),
                  ),
                  SizedBox(height: t.space8),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusControl),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space8,
        ),
        decoration: ShapeDecoration(
          color: selected ? t.brandSoft : t.sunk,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusControl),
            side: BorderSide(color: selected ? t.brandInk : t.line),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: selected ? t.brandInk : t.ink2,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _VoiceOptionRow extends StatelessWidget {
  const _VoiceOptionRow({
    required this.voice,
    required this.selected,
    required this.onTap,
  });

  final CraftVoiceSpec voice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusTile),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space12,
        ),
        decoration: ShapeDecoration(
          color: selected ? t.originalSoft : t.ground,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusTile),
            side: BorderSide(color: selected ? t.originalLine : t.line),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    voice.label,
                    style: tt.bodyMedium?.copyWith(
                      color: t.ink,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${voice.provider.toUpperCase()} · ${voice.locale}',
                    style: tt.bodySmall?.copyWith(color: t.ink3),
                  ),
                ],
              ),
            ),
            if (voice.isPro) ...[
              Icon(EnjoyIcons.crown, size: 16, color: t.brandInk),
              SizedBox(width: t.space8),
            ],
            if (selected)
              Icon(EnjoyIcons.check, size: 18, color: t.originalInk),
          ],
        ),
      ),
    );
  }
}

Future<CraftVoiceSpec?> showCraftVoiceSheet({
  required BuildContext context,
  required List<CraftVoiceSpec> voices,
  required CraftVoiceSpec? activeVoice,
}) async {
  final l10n = AppLocalizations.of(context)!;
  return showEnjoySheet<CraftVoiceSpec>(
    context: context,
    builder: (sheetCtx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              l10n.craftVoicePickerTitle,
              style: Theme.of(sheetCtx).textTheme.titleMedium,
            ),
          ),
          for (final voice in voices)
            ListTile(
              title: Text(voice.label),
              subtitle: Text(
                '${voice.provider.toUpperCase()} · ${voice.locale}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (voice.isPro)
                    Icon(
                      EnjoyIcons.crown,
                      size: 16,
                      color: EnjoyThemeTokens.of(sheetCtx).brandInk,
                    ),
                  if (voice.id == activeVoice?.id) ...[
                    const SizedBox(width: 8),
                    const Icon(EnjoyIcons.check),
                  ],
                ],
              ),
              onTap: () => Navigator.of(sheetCtx).pop(voice),
            ),
        ],
      ),
    ),
  );
}
