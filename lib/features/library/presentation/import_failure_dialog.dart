/// Recovery dialog shown when local media import, subtitle import, or ASR fails.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

enum ImportFailureAction { retry, chooseSubtitle, trySample }

/// Displays a recovery dialog with up to three exits: retry, manual subtitle
/// file selection, and starter sample clip fallback.
Future<ImportFailureAction?> showImportFailureDialog(
  BuildContext context, {
  required String message,
  String? title,
  bool showChooseSubtitle = true,
  bool showTrySample = true,
}) {
  final l10n = AppLocalizations.of(context)!;
  return showEnjoyAlertDialog<ImportFailureAction>(
    context: context,
    title: Text(title ?? l10n.importFailureTitle),
    content: Text(
      message,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: EnjoyThemeTokens.of(context).ink2,
      ),
    ),
    actionsBuilder: (ctx) => [
      EnjoyButton.secondary(
        onPressed: () => Navigator.pop(ctx),
        child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
      ),
      if (showTrySample)
        EnjoyButton.secondary(
          onPressed: () => Navigator.pop(ctx, ImportFailureAction.trySample),
          child: Text(l10n.importFailureTrySample),
        ),
      if (showChooseSubtitle)
        EnjoyButton.tonal(
          onPressed: () =>
              Navigator.pop(ctx, ImportFailureAction.chooseSubtitle),
          child: Text(l10n.importFailureChooseSubtitle),
        ),
      EnjoyButton.brand(
        onPressed: () => Navigator.pop(ctx, ImportFailureAction.retry),
        child: Text(l10n.retry),
      ),
    ],
  );
}
