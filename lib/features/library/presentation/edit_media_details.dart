/// Edit-details dialog for a library media item: rename + content language.
/// Reached from the player's ⋯ More → Media → Edit details and reusable from
/// library surfaces that already hold the [Media].
library;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/presentation/widgets/content_language_picker.dart';
import 'package:enjoy_player/features/player/application/player_metadata_notifier.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The two fields Edit details edits, as saved.
typedef MediaDetails = ({String title, String language});

/// Opens Edit details for the media holding [mediaId] — the player ⋯ More
/// entry point, which only has the id at hand. A row deleted while the player
/// is open surfaces an error notice instead of the dialog.
Future<void> editMediaDetailsForId(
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
  await editMediaDetails(context, ref, media);
}

/// Shows the Edit details dialog for [media]; saves through the repository
/// and patches the open player session (title + language) so the player top
/// bar and lookup language reflect the change without reopening the media.
Future<void> editMediaDetails(
  BuildContext context,
  WidgetRef ref,
  Media media,
) async {
  final l10n = AppLocalizations.of(context)!;
  final metadata = ref.read(playerMetadataProvider);
  final details = await _showEditDetailsDialog(context, ref, media);
  if (details == null || !context.mounted) return;

  final originalTitle = media.title.trim();
  final titleChanged = details.title != originalTitle;
  final languageChanged = !tagsEqual(details.language, media.language);
  if (!titleChanged && !languageChanged) return;

  try {
    await ref
        .read(mediaLibraryRepositoryProvider)
        .updateMediaDetails(
          media.id,
          title: titleChanged ? details.title : null,
          language: languageChanged ? details.language : null,
        );
    metadata.applyMediaDetailsUpdate(
      mediaId: media.id,
      kind: media.kind,
      title: titleChanged ? details.title : null,
      language: languageChanged ? details.language : null,
    );
    if (!context.mounted) return;
    AppNotice.success(context, l10n.mediaDetailsUpdated);
  } catch (_) {
    if (context.mounted) {
      AppNotice.error(context, l10n.mediaDetailsUpdateFailed);
    }
  }
}

Future<MediaDetails?> _showEditDetailsDialog(
  BuildContext context,
  WidgetRef ref,
  Media media,
) {
  return showEnjoyDialog<MediaDetails>(
    context: context,
    builder: (_) => _EditMediaDetailsDialog(media: media),
  );
}

class _EditMediaDetailsDialog extends ConsumerStatefulWidget {
  const _EditMediaDetailsDialog({required this.media});

  final Media media;

  @override
  ConsumerState<_EditMediaDetailsDialog> createState() =>
      _EditMediaDetailsDialogState();
}

class _EditMediaDetailsDialogState
    extends ConsumerState<_EditMediaDetailsDialog> {
  late final TextEditingController _controller;
  late String _language;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.media.title);
    _language = canonicalMediaLanguageTag(widget.media.language);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);

    return AlertDialog(
      title: Text(l10n.mediaEditDetails),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.mediaDetailsTitleLabel,
              ),
            ),
            SizedBox(height: t.space12),
            DecoratedBox(
              key: const ValueKey('edit-media-language-selector'),
              decoration: ShapeDecoration(
                color: t.paper,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(t.radiusControl),
                  side: BorderSide(color: t.line),
                ),
              ),
              child: EnjoyPressable(
                borderRadius: BorderRadius.circular(t.radiusControl),
                pressedScale: 1,
                washColor: t.sunk,
                semanticsLabel: l10n.mediaLanguagePickerTitle,
                onTap: Haptics.wrapTap(context, _pickLanguage),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: t.space12,
                    vertical: t.space12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.mediaLanguagePickerTitle,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: t.ink2),
                            ),
                            SizedBox(height: t.space4),
                            Text(
                              focusLanguageLabel(l10n, _language),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        EnjoyIcons.chevronRightDirectional,
                        size: 18,
                        color: t.ink3,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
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
            final title = value.text.trim();
            return EnjoyButton.brand(
              onPressed: title.isEmpty
                  ? null
                  : () => Navigator.pop(context, (
                      title: title,
                      language: _language,
                    )),
              child: Text(l10n.mediaDetailsSave),
            );
          },
        ),
      ],
    );
  }
}
