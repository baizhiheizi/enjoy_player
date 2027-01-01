/// YouTube URL import dialog and blocking import flow for Home / Library.
library;

import 'dart:async';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/blocking_progress_dialog.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/library/application/library_media_provider.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/presentation/widgets/content_language_picker.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

typedef _YoutubeImportSubmission = ({String url, String language});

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
  final auth = ref.read(authCtrlProvider).value;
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
  final submitted = await showEnjoyDialog<_YoutubeImportSubmission>(
    context: context,
    builder: (_) => const _YoutubeImportDialog(),
  );

  if (submitted == null || submitted.url.isEmpty) return;
  if (!context.mounted) return;

  final repository = ref.read(mediaLibraryRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  await _runBlockingImport(
    context,
    ref,
    progressLabel: (d) => d.youtubeImporting,
    import: (userId) async {
      final id = await repository.importYoutubeVideo(
        submitted.url,
        contentLanguage: submitted.language,
      );
      container.invalidate(libraryHomeRecentsProvider);
      return id;
    },
    importFailureLabel: (l10n) => l10n.youtubeImportInvalid,
  );
}

class _YoutubeImportDialog extends ConsumerStatefulWidget {
  const _YoutubeImportDialog();

  @override
  ConsumerState<_YoutubeImportDialog> createState() =>
      _YoutubeImportDialogState();
}

class _YoutubeImportDialogState extends ConsumerState<_YoutubeImportDialog> {
  final TextEditingController _controller = TextEditingController();
  String _language = kUnknownMediaLanguageTag;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final clip = await Clipboard.getData('text/plain');
    final text = clip?.text;
    if (text != null && text.isNotEmpty && mounted) {
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  Future<void> _pickLanguage() async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showContentLanguagePicker(
      context: context,
      ref: ref,
      selectedValue: _language,
      title: l10n.mediaLanguagePickerTitle,
    );
    if (!mounted || picked == null) return;
    setState(() => _language = picked);
  }

  void _submit() {
    final url = _controller.text.trim();
    if (url.isEmpty) return;
    Navigator.pop(context, (url: url, language: _language));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final hasExplicitLanguage = !tagsEqual(_language, kUnknownMediaLanguageTag);
    final actionHeight = compact ? t.iconButtonSizePhone : t.controlHeight;

    return AlertDialog(
      title: Text(l10n.youtubeImportTitle),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _controller,
                decoration: InputDecoration(hintText: l10n.youtubeImportHint),
                autofocus: true,
                maxLines: 3,
                minLines: 1,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
              SizedBox(height: t.space8),
              Wrap(
                spacing: t.space8,
                runSpacing: t.space8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: actionHeight),
                    child: EnjoyButton.ghost(
                      size: EnjoyButtonSize.medium,
                      icon: EnjoyIcons.paste,
                      onPressed: () => unawaited(_pasteFromClipboard()),
                      child: Text(
                        l10n.youtubePasteFromClipboard,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  EnjoyPressable(
                    key: const ValueKey('youtube-import-language-pill'),
                    onTap: () => unawaited(_pickLanguage()),
                    shape: const StadiumBorder(),
                    semanticsLabel: l10n.mediaLanguagePickerTitle,
                    child: Container(
                      constraints: BoxConstraints(minHeight: actionHeight),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: ShapeDecoration(
                        color: hasExplicitLanguage ? t.brandSoft : t.sunk,
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: hasExplicitLanguage
                                ? t.brandInk.withValues(alpha: 0.35)
                                : t.line,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            EnjoyIcons.language,
                            size: 14,
                            color: hasExplicitLanguage ? t.brandInk : t.ink3,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              hasExplicitLanguage
                                  ? focusLanguageLabel(l10n, _language)
                                  : l10n.mediaLanguagePickerTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.labelSmall?.copyWith(
                                color: hasExplicitLanguage
                                    ? t.brandInk
                                    : t.ink2,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        EnjoyButton.secondary(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (context, value, _) {
            final canImport = value.text.trim().isNotEmpty;
            return EnjoyButton.brand(
              onPressed: canImport ? _submit : null,
              child: Text(l10n.actionImport),
            );
          },
        ),
      ],
    );
  }
}
