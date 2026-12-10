/// Voice picker sheet for the Craft screen; distinct from the synthesize-tool
/// Azure dropdown in `voice_picker.dart`.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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
