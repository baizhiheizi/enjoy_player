/// Language, voice, and daily-echo controls above the Craft feed.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftTopControls extends StatelessWidget {
  const CraftTopControls({
    required this.targetLanguage,
    required this.activeVoice,
    required this.todayCount,
    required this.onPickLanguage,
    required this.onPickVoice,
    required this.onEchoToday,
    super.key,
  });

  final String targetLanguage;
  final CraftVoiceSpec? activeVoice;
  final int todayCount;
  final VoidCallback onPickLanguage;
  final VoidCallback onPickVoice;
  final VoidCallback? onEchoToday;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    return Wrap(
      spacing: t.space8,
      runSpacing: t.space8,
      children: [
        EnjoyButton.secondary(
          size: EnjoyButtonSize.small,
          icon: EnjoyIcons.language,
          onPressed: onPickLanguage,
          child: Text(focusLanguageLabel(l10n, targetLanguage)),
        ),
        EnjoyButton.secondary(
          size: EnjoyButtonSize.small,
          icon: activeVoice?.isPro == true
              ? EnjoyIcons.crown
              : EnjoyIcons.speak,
          onPressed: onPickVoice,
          child: Text(activeVoice?.label ?? l10n.craftVoiceLabel),
        ),
        if (onEchoToday != null)
          EnjoyButton.tonal(
            size: EnjoyButtonSize.small,
            icon: EnjoyIcons.repeat,
            onPressed: onEchoToday,
            child: Text(l10n.craftEchoToday(todayCount)),
          ),
      ],
    );
  }
}
