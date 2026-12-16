/// Shared import flow for Home / Library.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/blocking_progress_dialog.dart';
import 'package:enjoy_player/data/files/media_resolver.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/anchored_popover_route.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/library/application/library_media_provider.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/presentation/widgets/content_language_picker.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/transcript/application/all_transcripts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/application/video_row_for_media_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Runs [import] behind the shared blocking-progress scaffold: shows the
/// progress dialog, waits a frame, checks auth, then dismisses the dialog
/// and either opens the player or surfaces an error notice.
Future<void> _runBlockingImport(
  BuildContext context,
  WidgetRef ref, {
  required String Function(AppLocalizations) progressLabel,
  required Future<String> Function(String signedInUserId) import,
  required String Function(AppLocalizations) importFailureLabel,
  required String unsupportedFileLabel,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final auth = ref.read(authCtrlProvider).valueOrNull;
  String? mediaId;
  try {
    mediaId = await runWithBlockingProgress<String?>(
      context: context,
      label: progressLabel,
      work: () async {
        if (auth is! AuthSignedIn) return null;
        return import(auth.profile.id);
      },
    );
  } on AppFailure catch (e) {
    if (!context.mounted) return;
    AppNotice.error(
      context,
      e is UnsupportedImportFileFailure ? unsupportedFileLabel : e.message,
    );
    return;
  } catch (_) {
    if (!context.mounted) return;
    AppNotice.error(context, importFailureLabel(l10n));
    return;
  }
  if (!context.mounted || mediaId == null) return;
  openPlayerRoute(context, mediaId);
}

Future<void> importMediaFromPicker(BuildContext context, WidgetRef ref) async {
  final pick = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: kFilePickerLocalImportExtensions,
  );
  if (pick == null) return;
  final path = pick.path;
  if (path == null) return;
  if (!context.mounted) return;

  final contentLanguage = await showContentLanguagePicker(
    context: context,
    ref: ref,
  );
  if (contentLanguage == null || !context.mounted) return;

  final repository = ref.read(mediaLibraryRepositoryProvider);
  await _runBlockingImport(
    context,
    ref,
    progressLabel: (d) => d.importingMedia,
    import: (userId) => repository.importMedia(
      XFile(path),
      signedInUserId: userId,
      contentLanguage: contentLanguage,
    ),
    importFailureLabel: (l10n) => l10n.importMediaFailed,
    unsupportedFileLabel: AppLocalizations.of(
      context,
    )!.importUnsupportedFileType,
  );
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

/// Import chooser: file, YouTube URL, or Craft. Desktop windows with an
/// [anchor] (the Import button) get a menu dropped under it; otherwise a
/// bottom sheet.
Future<void> showImportChooser(
  BuildContext context,
  WidgetRef ref, {
  BuildContext? anchor,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final options = <(IconData, String, VoidCallback)>[
    (
      EnjoyIcons.folder,
      l10n.importFromFile,
      () => unawaited(importMediaFromPicker(context, ref)),
    ),
    (
      EnjoyIcons.videoLibrary,
      l10n.importFromYoutube,
      () => unawaited(importYoutubeFromDialog(context, ref)),
    ),
    (
      EnjoyIcons.sparkle,
      l10n.importCraftFromText,
      () => unawaited(context.push('/craft')),
    ),
  ];

  final anchorBox = anchor?.findRenderObject();
  if (!isMobilePlatform && anchorBox is RenderBox && anchorBox.hasSize) {
    final overlay =
        Navigator.of(anchor!).overlay!.context.findRenderObject()! as RenderBox;
    final topLeft = anchorBox.localToGlobal(
      Offset(0, anchorBox.size.height + 6),
      ancestor: overlay,
    );
    final bottomRight = anchorBox.localToGlobal(
      anchorBox.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );
    final rightInset = (overlay.size.width - bottomRight.dx).clamp(
      12.0,
      overlay.size.width,
    );
    final picked = await Navigator.of(anchor, rootNavigator: true).push<int>(
      AnchoredPopoverRoute<int>(
        barrierLabel: l10n.actionImport,
        insets: (_) => EdgeInsets.only(top: topLeft.dy, right: rightInset),
        slideOffset: const Offset(0, -0.02),
        builder: (menuCtx) {
          final t = EnjoyThemeTokens.of(menuCtx);
          return Material(
            type: MaterialType.transparency,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 228, maxWidth: 292),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: t.raised,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(t.radiusCard),
                    side: BorderSide(color: t.line),
                  ),
                  shadows: t.shadowFloat,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, (icon, label, _)) in options.indexed)
                        EnjoyOptionRow(
                          leading: EnjoyIconTile(
                            icon: icon,
                            size: 28,
                            tone: i == 2
                                ? EnjoyIconTileTone.brand
                                : EnjoyIconTileTone.neutral,
                          ),
                          title: label,
                          showSelectedCheck: false,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          minHeight: 40,
                          onTap: () => Navigator.of(menuCtx).pop(i),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    if (picked != null) options[picked].$3();
    return;
  }

  await showEnjoySheet<void>(
    context: context,
    builder: (ctx) {
      final t = EnjoyThemeTokens.of(ctx);
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(t.space12, 0, t.space12, t.space12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PaddedSheetDragHandle(),
              for (final (i, (icon, label, onTap)) in options.indexed)
                EnjoyOptionRow(
                  leading: EnjoyIconTile(
                    icon: icon,
                    size: 30,
                    tone: i == 2
                        ? EnjoyIconTileTone.brand
                        : EnjoyIconTileTone.neutral,
                  ),
                  title: label,
                  showSelectedCheck: false,
                  onTap: () {
                    Navigator.pop(ctx);
                    onTap();
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> importYoutubeFromDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context)!;
  var urlText = '';

  final submitted = await showEnjoyAlertDialog<String>(
    context: context,
    title: Text(l10n.youtubeImportTitle),
    content: _YoutubeImportDialogContent(
      l10n: l10n,
      onChanged: (value) => urlText = value,
    ),
    actionsBuilder: (ctx) => [
      EnjoyButton.secondary(
        onPressed: () => Navigator.pop(ctx),
        child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
      ),
      EnjoyButton.brand(
        onPressed: () => Navigator.pop(ctx, urlText.trim()),
        child: Text(l10n.actionImport),
      ),
    ],
  );

  if (submitted == null || submitted.isEmpty) return;
  if (!context.mounted) return;

  final repository = ref.read(mediaLibraryRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  await _runBlockingImport(
    context,
    ref,
    progressLabel: (d) => d.youtubeImporting,
    import: (userId) async {
      final id = await repository.importYoutubeVideo(
        submitted,
        contentLanguage: kUnknownMediaLanguageTag,
      );
      container.invalidate(libraryHomeRecentsProvider);
      return id;
    },
    importFailureLabel: (l10n) => l10n.youtubeImportInvalid,
    unsupportedFileLabel: AppLocalizations.of(context)!.youtubeImportInvalid,
  );
}

bool _openMediaHasTranscripts(ProviderContainer container, String mediaId) {
  if (container.read(transcriptLinesForMediaProvider(mediaId).exists)) {
    final lines = container
        .read(transcriptLinesForMediaProvider(mediaId))
        .valueOrNull;
    if (lines != null && lines.isNotEmpty) return true;
  }
  if (container.read(allTranscriptsForMediaProvider(mediaId).exists)) {
    final tracks = container
        .read(allTranscriptsForMediaProvider(mediaId))
        .valueOrNull;
    if (tracks != null && tracks.isNotEmpty) return true;
  }
  if (container.read(transcriptHasLinesForMediaProvider(mediaId).exists)) {
    return container
            .read(transcriptHasLinesForMediaProvider(mediaId))
            .valueOrNull ??
        false;
  }
  return false;
}

/// Invalidates cached metadata and triggers a fresh transcript resolve when
/// an open video's language changes while it still has no transcripts.
void notifyOpenPlayerLanguageUpdated(
  ProviderContainer container, {
  required String mediaId,
  required MediaKind kind,
  required String language,
  String? updatedTitle,
}) {
  if (container.read(videoRowForMediaProvider(mediaId).exists)) {
    container.invalidate(videoRowForMediaProvider(mediaId));
  }
  final session = container.read(playerControllerProvider);
  if (session?.mediaId != mediaId) return;

  container
      .read(playerControllerProvider.notifier)
      .applySessionPatch(
        session!.copyWith(mediaTitle: updatedTitle, language: language),
      );
  if (kind == MediaKind.video &&
      container.read(transcriptFetchCtrlProvider(mediaId).exists) &&
      container.read(authCtrlProvider).valueOrNull is AuthSignedIn &&
      !_openMediaHasTranscripts(container, mediaId)) {
    unawaited(
      container
          .read(transcriptFetchCtrlProvider(mediaId).notifier)
          .resolveAfterLanguageChange(signedIn: true),
    );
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
  final container = ProviderScope.containerOf(context, listen: false);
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
    notifyOpenPlayerLanguageUpdated(
      container,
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

class _YoutubeImportDialogContent extends StatefulWidget {
  const _YoutubeImportDialogContent({
    required this.l10n,
    required this.onChanged,
  });

  final AppLocalizations l10n;
  final ValueChanged<String> onChanged;

  @override
  State<_YoutubeImportDialogContent> createState() =>
      _YoutubeImportDialogContentState();
}

class _YoutubeImportDialogContentState
    extends State<_YoutubeImportDialogContent> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            onChanged: widget.onChanged,
            decoration: InputDecoration(
              hintText: widget.l10n.youtubeImportHint,
            ),
            autofocus: true,
            maxLines: 3,
            minLines: 1,
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () async {
                final clip = await Clipboard.getData('text/plain');
                final t = clip?.text;
                if (t != null && t.isNotEmpty && mounted) {
                  _controller.text = t;
                  widget.onChanged(t);
                }
              },
              icon: const Icon(EnjoyIcons.paste, size: 18),
              label: Text(widget.l10n.youtubePasteFromClipboard),
            ),
          ),
        ],
      ),
    );
  }
}
