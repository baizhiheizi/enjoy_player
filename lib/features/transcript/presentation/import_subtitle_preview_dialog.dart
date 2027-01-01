/// Preview dialog for importing bilingual subtitle files with track split and
/// primary/translation role assignment.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:enjoy_player/domain/subtitle/bilingual_subtitle_splitter.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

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
}) {
  return showEnjoyDialog<SubtitleImportPlan>(
    context: context,
    builder: (_) => _ImportSubtitlePreviewDialog(
      fileName: fileName,
      encoding: encoding,
      singleTrackLines: singleTrackLines,
      split: split,
      initialPrimaryLanguage: initialPrimaryLanguage,
      initialSecondaryLanguage: initialSecondaryLanguage,
    ),
  );
}

class _ImportSubtitlePreviewDialog extends StatefulWidget {
  const _ImportSubtitlePreviewDialog({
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
  State<_ImportSubtitlePreviewDialog> createState() =>
      _ImportSubtitlePreviewDialogState();
}

class _ImportSubtitlePreviewDialogState
    extends State<_ImportSubtitlePreviewDialog> {
  late final TextEditingController _primaryCtrl;
  late final TextEditingController _secondaryCtrl;
  late BilingualSplitResult _split;
  bool _splitEnabled = true;
  late bool _canConfirm;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _split = widget.split;
    _primaryCtrl = TextEditingController(text: widget.initialPrimaryLanguage);
    _secondaryCtrl = TextEditingController(
      text: widget.initialSecondaryLanguage,
    );
    _canConfirm = _primaryCtrl.text.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _primaryCtrl.dispose();
    _secondaryCtrl.dispose();
    super.dispose();
  }

  void _syncCanConfirm() {
    final next = _primaryCtrl.text.trim().isNotEmpty;
    if (next != _canConfirm) {
      setState(() => _canConfirm = next);
    }
  }

  void _swapTracks() {
    setState(() {
      _split = _split.swapped();
      final prevPrimary = _primaryCtrl.text;
      _primaryCtrl.text = _secondaryCtrl.text;
      _secondaryCtrl.text = prevPrimary;
      _canConfirm = _primaryCtrl.text.trim().isNotEmpty;
      _validationError = null;
    });
  }

  void _confirm(AppLocalizations l10n) {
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

    return AlertDialog(
      title: Text(l10n.subtitlesImportPreviewTitle),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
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
              EnjoySegmentedControl<bool>(
                expand: true,
                value: _splitEnabled,
                segments: [
                  EnjoySegment<bool>(
                    value: true,
                    label: l10n.subtitlesImportSplitModeSplit,
                  ),
                  EnjoySegment<bool>(
                    value: false,
                    label: l10n.subtitlesImportSplitModeSingle,
                  ),
                ],
                onChanged: (next) {
                  setState(() {
                    _splitEnabled = next;
                    _validationError = null;
                  });
                },
              ),
              SizedBox(height: t.space12),
              EnjoyLabeledField(
                label: _splitEnabled
                    ? l10n.subtitlesImportPrimaryLanguageLabel
                    : l10n.subtitlesImportLanguageFieldLabel,
                child: TextField(
                  controller: _primaryCtrl,
                  textCapitalization: TextCapitalization.none,
                  onChanged: (_) => _syncCanConfirm(),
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
                SizedBox(height: t.space4),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: EnjoyButton.ghost(
                    size: EnjoyButtonSize.small,
                    onPressed: _swapTracks,
                    icon: EnjoyIcons.swap,
                    child: Text(l10n.subtitlesImportSwapTracks),
                  ),
                ),
                if (samples.isNotEmpty) ...[
                  SizedBox(height: t.space4),
                  for (final pair in samples)
                    Container(
                      margin: EdgeInsets.only(bottom: t.space8),
                      padding: EdgeInsets.all(t.space8),
                      decoration: ShapeDecoration(
                        color: t.sunk,
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(t.radiusControl),
                        ),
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
      ),
      actions: [
        EnjoyButton.secondary(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        EnjoyButton.brand(
          onPressed: _canConfirm ? () => _confirm(l10n) : null,
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}
