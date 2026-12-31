/// Delete, language-edit, and overflow action-sheet flows for library media items.
library;

import 'dart:async';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/presentation/edit_media_details.dart';
import 'package:enjoy_player/features/library/presentation/widgets/content_language_picker.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_metadata_notifier.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _MediaActionChoice { editDetails, editLanguage, delete }

/// Presents a Duet action sheet/dialog for [media] exposing Edit details,
/// Edit language, and Delete.
Future<void> showLibraryMediaActionsSheet(
  BuildContext context,
  WidgetRef ref,
  Media media,
) async {
  final l10n = AppLocalizations.of(context)!;
  final choice = await showEnjoyAdaptiveSheet<_MediaActionChoice>(
    context: context,
    builder: (sheetCtx) {
      final t = EnjoyThemeTokens.of(sheetCtx);
      final tt = Theme.of(sheetCtx).textTheme;
      final isCompact = MediaQuery.sizeOf(sheetCtx).width < t.breakpointCompact;
      final content = ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isCompact ? double.infinity : 360,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            t.space12,
            isCompact ? 0 : t.space12,
            t.space12,
            t.space12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isCompact) const PaddedSheetDragHandle(),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  t.space12,
                  t.space4,
                  t.space12,
                  t.space8,
                ),
                child: Text(
                  media.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              ),
              EnjoyOptionRow(
                leading: const Icon(EnjoyIcons.edit),
                title: l10n.mediaEditDetails,
                showSelectedCheck: false,
                onTap: () =>
                    Navigator.pop(sheetCtx, _MediaActionChoice.editDetails),
              ),
              EnjoyOptionRow(
                leading: const Icon(EnjoyIcons.language),
                title: l10n.mediaEditLanguage,
                showSelectedCheck: false,
                onTap: () =>
                    Navigator.pop(sheetCtx, _MediaActionChoice.editLanguage),
              ),
              EnjoyOptionRow(
                leading: const Icon(EnjoyIcons.delete),
                title: l10n.libraryDeleteMediaTooltip,
                destructive: true,
                showSelectedCheck: false,
                onTap: () => Navigator.pop(sheetCtx, _MediaActionChoice.delete),
              ),
            ],
          ),
        ),
      );
      return isCompact ? SafeArea(top: false, child: content) : content;
    },
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case _MediaActionChoice.editDetails:
      unawaited(editMediaDetails(context, ref, media));
    case _MediaActionChoice.editLanguage:
      unawaited(editMediaLanguage(context, ref, media));
    case _MediaActionChoice.delete:
      unawaited(confirmAndDeleteMedia(context, ref, media));
  }
}

Future<void> confirmAndDeleteMedia(
  BuildContext context,
  WidgetRef ref,
  Media media,
) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showEnjoyConfirmDialog(
    context: context,
    title: l10n.libraryDeleteMediaTitle,
    message: l10n.libraryDeleteMediaMessage(media.title),
    confirmLabel: MaterialLocalizations.of(context).deleteButtonTooltip,
    destructive: true,
  );
  if (confirmed != true || !context.mounted) return;
  try {
    final session = ref.read(playerControllerProvider);
    await ref.read(mediaLibraryRepositoryProvider).deleteMedia(media.id);
    if (!context.mounted) return;
    if (session?.mediaId == media.id) {
      await ref.read(playerControllerProvider.notifier).clear();
    }
    if (!context.mounted) return;
    final openId = GoRouterState.of(context).pathParameters['mediaId'];
    if (openId == media.id) {
      context.pop();
    }
    if (!context.mounted) return;
    AppNotice.success(context, l10n.libraryMediaDeleted);
  } catch (_) {
    if (context.mounted) {
      AppNotice.error(context, l10n.libraryDeleteFailed);
    }
  }
}

Future<void> editMediaLanguageForId(
  BuildContext context,
  WidgetRef ref,
  String mediaId,
) async {
  final l10n = AppLocalizations.of(context)!;
  final media = await ref.read(mediaRegistryProvider).getById(mediaId);
  if (!context.mounted) return;
  if (media == null) {
    AppNotice.error(context, l10n.mediaDetailsMissing);
    return;
  }
  await editMediaLanguage(context, ref, media);
}

Future<void> editMediaLanguage(
  BuildContext context,
  WidgetRef ref,
  Media media,
) async {
  final l10n = AppLocalizations.of(context)!;
  final repository = ref.read(mediaLibraryRepositoryProvider);
  final metadata = ref.read(playerMetadataProvider);
  final picked = await showContentLanguagePicker(
    context: context,
    ref: ref,
    selectedValue: media.language,
    title: l10n.mediaEditLanguage,
  );
  if (picked == null || !context.mounted) return;
  if (tagsEqual(picked, media.language)) return;

  try {
    await repository.updateMediaLanguage(media.id, picked);
    metadata.applyMediaDetailsUpdate(
      mediaId: media.id,
      kind: media.kind,
      language: picked,
    );
    if (!context.mounted) return;
    AppNotice.success(context, l10n.mediaLanguageUpdated);
  } catch (_) {
    if (context.mounted) {
      AppNotice.error(context, l10n.mediaLanguageUpdateFailed);
    }
  }
}
