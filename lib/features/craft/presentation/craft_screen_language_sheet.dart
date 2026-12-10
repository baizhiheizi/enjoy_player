/// Target-language picker sheet for the Craft screen.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

Future<String?> showCraftLanguageSheet({
  required BuildContext context,
  required String targetLanguage,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final choices = focusLanguageChoices(l10n);
  return showEnjoySheet<String>(
    context: context,
    builder: (sheetCtx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final choice in choices)
            ListTile(
              title: Text(choice.label),
              trailing: choice.value == targetLanguage
                  ? const Icon(EnjoyIcons.check)
                  : null,
              onTap: () => Navigator.of(sheetCtx).pop(choice.value),
            ),
        ],
      ),
    ),
  );
}
