/// Preview dialog for importing bilingual subtitle files with track split and
/// primary/translation role assignment.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/data/subtitle/bilingual_subtitle_splitter.dart';
import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class SubtitleImportPlan {
  const SubtitleImportPlan({
    required this.primaryLanguage,
    required this.primaryLines,
    required this.encoding,
    this.splitBilingual = false,
    this.secondaryLanguage,
    this.secondaryLines = const [],
  });

  final String primaryLanguage;
  final List<TranscriptLine> primaryLines;
  final SubtitleEncoding encoding;
  final bool splitBilingual;
  final String? secondaryLanguage;
  final List<TranscriptLine> secondaryLines;
}

/// Shows bilingual split preview and returns the confirmed [SubtitleImportPlan],
/// or null if cancelled.
Future<SubtitleImportPlan?> showImportSubtitlePreviewDialog(
  BuildContext context, {
  required String fileName,
  required SubtitleEncoding encoding,
  required List<TranscriptLine> singleTrackLines,
  required BilingualSplitResult split,
  required String initialPrimaryLanguage,
  required String initialSecondaryLanguage,
}) async {
  final contentKey = GlobalKey<_SubtitlePreviewContentState>();
  return showEnjoyAlertDialog<SubtitleImportPlan>(
    context: context,
    title: Text(AppLocalizations.of(context)!.subtitlesImportPreviewTitle),
    content: _SubtitlePreviewContent(
      key: contentKey,
      fileName: fileName,
      encoding: encoding,
      singleTrackLines: singleTrackLines,
      split: split,
      initialPrimaryLanguage: initialPrimaryLanguage,
      initialSecondaryLanguage: initialSecondaryLanguage,
    ),
    actionsBuilder: (ctx) => [
      EnjoyButton.secondary(
        onPressed: () => Navigator.pop(ctx),
        child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
      ),
      EnjoyButton.brand(
        onPressed: () =>
            contentKey.currentState?.confirm(AppLocalizations.of(ctx)!),
        child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
      ),
    ],
  );
}

class _SubtitlePreviewContent extends StatefulWidget {
  const _SubtitlePreviewContent({
    super.key,
    required this.fileName,
    required this.encoding,
    required this.singleTrackLines,
    required this.split,
    required this.initialPrimaryLanguage,
    required this.initialSecondaryLanguage,
  });

  final String fileName;
  final SubtitleEncoding encoding;
  final List<TranscriptLine> singleTrackLines;
  final BilingualSplitResult split;
  final String initialPrimaryLanguage;
  final String initialSecondaryLanguage;

  @override
  State<_SubtitlePreviewContent> createState() =>
      _SubtitlePreviewContentState();
}

class _SubtitlePreviewContentState extends State<_SubtitlePreviewContent> {
  late final TextEditingController _primaryCtrl;
  late final TextEditingController _secondaryCtrl;
  late BilingualSplitResult _split;
  bool _splitEnabled = true;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _split = widget.split;
    _primaryCtrl = TextEditingController(text: widget.initialPrimaryLanguage);
    _secondaryCtrl = TextEditingController(
      text: widget.initialSecondaryLanguage,
    );
  }

  @override
  void dispose() {
    _primaryCtrl.dispose();
    _secondaryCtrl.dispose();
    super.dispose();
  }

  void _swapTracks() {
    setState(() {
      _split = _split.swapped();
      final prevPrimary = _primaryCtrl.text;
      _primaryCtrl.text = _secondaryCtrl.text;
      _secondaryCtrl.text = prevPrimary;
      _validationError = null;
    });
  }

  void confirm(AppLocalizations l10n) {
    final primaryLang = _primaryCtrl.text.trim();
    if (primaryLang.isEmpty) return;

    if (!_splitEnabled) {
      Navigator.pop(
        context,
        SubtitleImportPlan(
          primaryLanguage: primaryLang,
          primaryLines: widget.singleTrackLines,
          encoding: widget.encoding,
        ),
      );
      return;
    }

    final secondaryLang = _secondaryCtrl.text.trim();
    if (secondaryLang.isEmpty ||
        secondaryLang.toLowerCase() == primaryLang.toLowerCase()) {
      setState(() {
        _validationError = l10n.subtitlesImportSameLanguageError;
      });
      return;
    }

    Navigator.pop(
      context,
      SubtitleImportPlan(
        primaryLanguage: primaryLang,
        primaryLines: _split.primaryLines,
        encoding: widget.encoding,
        splitBilingual: true,
        secondaryLanguage: secondaryLang,
        secondaryLines: _split.secondaryLines,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final theme = Theme.of(context);
    final samples = _split.samplePairs(limit: 3);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.subtitlesImportPreviewMeta(
                widget.encoding.label,
                widget.singleTrackLines.length,
              ),
              style: theme.textTheme.bodySmall?.copyWith(color: t.ink2),
            ),
            SizedBox(height: t.space8),
            Text(
              l10n.subtitlesImportPreviewHint,
              style: theme.textTheme.bodySmall?.copyWith(color: t.ink3),
            ),
            SizedBox(height: t.space12),
            Wrap(
              spacing: t.space8,
              runSpacing: t.space8,
              children: [
                ChoiceChip(
                  label: Text(l10n.subtitlesImportSplitModeSplit),
                  selected: _splitEnabled,
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _splitEnabled = true;
                        _validationError = null;
                      });
                    }
                  },
                ),
                ChoiceChip(
                  label: Text(l10n.subtitlesImportSplitModeSingle),
                  selected: !_splitEnabled,
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _splitEnabled = false;
                        _validationError = null;
                      });
                    }
                  },
                ),
              ],
            ),
            SizedBox(height: t.space12),
            EnjoyLabeledField(
              label: _splitEnabled
                  ? l10n.subtitlesImportPrimaryLanguageLabel
                  : l10n.subtitlesImportLanguageFieldLabel,
              child: TextField(
                controller: _primaryCtrl,
                textCapitalization: TextCapitalization.none,
              ),
            ),
            if (_splitEnabled) ...[
              SizedBox(height: t.space8),
              EnjoyLabeledField(
                label: l10n.subtitlesImportSecondaryLanguageLabel,
                child: TextField(
                  controller: _secondaryCtrl,
                  textCapitalization: TextCapitalization.none,
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _swapTracks,
                  icon: const Icon(EnjoyIcons.swap, size: 18),
                  label: Text(l10n.subtitlesImportSwapTracks),
                ),
              ),
              if (samples.isNotEmpty) ...[
                SizedBox(height: t.space4),
                for (final pair in samples)
                  Container(
                    margin: EdgeInsets.only(bottom: t.space8),
                    padding: EdgeInsets.all(t.space8),
                    decoration: BoxDecoration(
                      color: t.sunk,
                      borderRadius: BorderRadius.circular(t.radiusControl),
                      border: Border.all(color: t.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${l10n.subtitlesImportPreviewPrimaryLabel}: ${pair.primary}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: t.ink,
                          ),
                        ),
                        SizedBox(height: t.space4),
                        Text(
                          '${l10n.subtitlesImportPreviewTranslationLabel}: ${pair.secondary}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: t.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
            if (_validationError != null) ...[
              SizedBox(height: t.space4),
              Text(
                _validationError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
