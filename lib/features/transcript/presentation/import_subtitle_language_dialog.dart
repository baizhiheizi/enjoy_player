/// Shared dialog: choose BCP-47 language before importing a subtitle file.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

export 'package:enjoy_player/data/subtitle/subtitle_filename.dart';

/// Language choice for ASR generation. A null [language] requests auto-detect.
final class AsrLanguageSelection {
  const AsrLanguageSelection.autoDetect() : language = null;

  const AsrLanguageSelection.explicit(this.language);

  final String? language;
}

/// Returns trimmed language code, or null if cancelled.
Future<String?> showImportSubtitleLanguageDialog(
  BuildContext context, {
  required String initialLanguage,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final ctrl = TextEditingController(text: initialLanguage);
  return showEnjoyAlertDialog<String>(
    context: context,
    title: Text(l10n.subtitlesImportLanguageTitle),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.subtitlesImportLanguageHint,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        SizedBox(height: EnjoyThemeTokens.of(context).space12),
        EnjoyLabeledField(
          label: l10n.subtitlesImportLanguageFieldLabel,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.none,
          ),
        ),
      ],
    ),
    actionsBuilder: (ctx) => [
      EnjoyButton.secondary(
        onPressed: () => Navigator.pop(ctx),
        child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
      ),
      EnjoyButton.brand(
        onPressed: () => Navigator.pop(ctx, ctrl.text),
        child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
      ),
    ],
  );
}

/// Lets the learner choose an ASR language or ask the provider to auto-detect.
Future<AsrLanguageSelection?> showAsrLanguageDialog(
  BuildContext context, {
  required String initialLanguage,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final ctrl = TextEditingController(text: initialLanguage);
  var autoDetect = false;
  return showEnjoyAlertDialog<AsrLanguageSelection>(
    context: context,
    title: Text(l10n.asrLanguageTitle),
    content: StatefulBuilder(
      builder: (context, setState) {
        final t = EnjoyThemeTokens.of(context);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EnjoyPressable(
              onTap: () => setState(() => autoDetect = !autoDetect),
              borderRadius: BorderRadius.circular(t.radiusControl),
              washColor: t.sunk,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    EnjoyCheckbox(
                      value: autoDetect,
                      onChanged: (value) => setState(() => autoDetect = value),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.asrLanguageAutoDetect,
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: t.ink),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: t.space8),
            EnjoyLabeledField(
              label: l10n.subtitlesImportLanguageFieldLabel,
              child: TextField(
                controller: ctrl,
                enabled: !autoDetect,
                textCapitalization: TextCapitalization.none,
              ),
            ),
          ],
        );
      },
    ),
    actionsBuilder: (ctx) => [
      EnjoyButton.secondary(
        onPressed: () => Navigator.pop(ctx),
        child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
      ),
      EnjoyButton.brand(
        onPressed: () {
          final language = ctrl.text.trim();
          if (!autoDetect && language.isEmpty) return;
          Navigator.pop(
            ctx,
            autoDetect
                ? const AsrLanguageSelection.autoDetect()
                : AsrLanguageSelection.explicit(language),
          );
        },
        child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
      ),
    ],
  );
}
