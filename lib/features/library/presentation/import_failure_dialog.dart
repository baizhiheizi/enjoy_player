/// Recovery dialog shown when local media import, subtitle import, or ASR fails.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum ImportFailureAction { retry, chooseSubtitle, trySample }

/// Displays a recovery dialog with Cancel + Retry actions and optional
/// secondary recovery rows inside the dialog body.
Future<ImportFailureAction?> showImportFailureDialog(
  BuildContext context, {
  required String message,
  String? title,
  bool showChooseSubtitle = true,
  bool showTrySample = true,
}) {
  final l10n = AppLocalizations.of(context)!;
  return showEnjoyDialog<ImportFailureAction>(
    context: context,
    builder: (dialogCtx) {
      final t = EnjoyThemeTokens.of(dialogCtx);
      final tt = Theme.of(dialogCtx).textTheme;
      final options = <(IconData, String, ImportFailureAction)>[
        if (showChooseSubtitle)
          (
            EnjoyIcons.subtitles,
            l10n.importFailureChooseSubtitle,
            ImportFailureAction.chooseSubtitle,
          ),
        if (showTrySample)
          (
            EnjoyIcons.sparkle,
            l10n.importFailureTrySample,
            ImportFailureAction.trySample,
          ),
      ];

      return AlertDialog(
        title: Text(title ?? l10n.importFailureTitle),
        content: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(message, style: tt.bodyMedium?.copyWith(color: t.ink2)),
                if (options.isNotEmpty) ...[
                  SizedBox(height: t.space16),
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: t.sunk,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(t.radiusControl),
                        side: BorderSide(color: t.line),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(t.space4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, (icon, label, action))
                              in options.indexed) ...[
                            if (i > 0)
                              Divider(height: 1, thickness: 1, color: t.line),
                            EnjoyOptionRow(
                              leading: Icon(icon, size: 18, color: t.ink2),
                              title: label,
                              showSelectedCheck: false,
                              onTap: () => Navigator.pop(dialogCtx, action),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          EnjoyButton.secondary(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(MaterialLocalizations.of(dialogCtx).cancelButtonLabel),
          ),
          EnjoyButton.brand(
            onPressed: () =>
                Navigator.pop(dialogCtx, ImportFailureAction.retry),
            child: Text(l10n.retry),
          ),
        ],
      );
    },
  );
}
