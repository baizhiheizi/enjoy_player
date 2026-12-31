/// Overflow more-menu for a Craft entry card.
library;

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_edit_dialog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_edit_dialog.dart'
    show CraftEditSourceCallback, showCraftEntryEditSourceDialog;

Future<void> showCraftEntryMoreMenu(
  BuildContext context, {
  required CraftEntryModel entry,
  required CraftEditSourceCallback onEditSource,
  CraftFailure? Function()? readEditFailure,
  required VoidCallback onDelete,
  required Future<void> Function() onSaveAllChunks,
  Future<void> Function()? onSaveToLibrary,
  Future<void> Function()? onDownloadAudio,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final t = EnjoyThemeTokens.of(context);
  final action = await showEnjoySheet<String>(
    context: context,
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(t.space16, 0, t.space16, t.space16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PaddedSheetDragHandle(),
            ListTile(
              leading: const Icon(EnjoyIcons.pencil),
              title: Text(l10n.craftEditSourceTitle),
              onTap: () => Navigator.of(sheetCtx).pop('edit'),
            ),
            ListTile(
              leading: const Icon(EnjoyIcons.copy),
              title: Text(l10n.craftCopyExpressionAction),
              onTap: () => Navigator.of(sheetCtx).pop('copy'),
            ),
            if (entry.highlights.isNotEmpty)
              ListTile(
                leading: const Icon(EnjoyIcons.bookmarkAdd),
                title: Text(l10n.craftSaveAllChunksAction),
                onTap: () => Navigator.of(sheetCtx).pop('save_all'),
              ),
            if (onSaveToLibrary != null)
              ListTile(
                leading: const Icon(EnjoyIcons.libraryAdd),
                title: Text(l10n.craftSaveToLibraryAction),
                onTap: () => Navigator.of(sheetCtx).pop('save_library'),
              ),
            if (onDownloadAudio != null)
              ListTile(
                leading: const Icon(EnjoyIcons.download),
                title: Text(l10n.craftDownloadAudioAction),
                onTap: () => Navigator.of(sheetCtx).pop('download'),
              ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(EnjoyIcons.delete, color: t.danger),
              title: Text(
                l10n.craftDeleteAction,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: t.danger),
              ),
              onTap: () => Navigator.of(sheetCtx).pop('delete'),
            ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || action == null) return;
  switch (action) {
    case 'edit':
      await showCraftEntryEditSourceDialog(
        context,
        entry: entry,
        onEditSource: onEditSource,
        readFailure: readEditFailure,
      );
    case 'copy':
      await Clipboard.setData(ClipboardData(text: entry.activeText));
      if (context.mounted) {
        AppNotice.success(context, l10n.craftCopiedToClipboard);
      }
    case 'save_all':
      await onSaveAllChunks();
    case 'save_library':
      await onSaveToLibrary?.call();
    case 'download':
      await onDownloadAudio?.call();
    case 'delete':
      onDelete();
  }
}
