/// YouTube URL import dialog and blocking import flow for Home / Library.
library;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/blocking_progress_dialog.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/library/application/library_media_provider.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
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
    AppNotice.error(context, e.message);
    return;
  } catch (_) {
    if (!context.mounted) return;
    AppNotice.error(context, importFailureLabel(l10n));
    return;
  }
  if (!context.mounted || mediaId == null) return;
  openPlayerRoute(context, mediaId);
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
  );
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
