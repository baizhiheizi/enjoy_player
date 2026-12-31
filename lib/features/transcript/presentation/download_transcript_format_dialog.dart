/// Shared dialog: pick SRT or VTT before downloading the transcript.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/domain/subtitle/subtitle_serializer.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Returns the chosen format, or null when the dialog is dismissed.
Future<SubtitleExportFormat?> showTranscriptExportFormatDialog(
  BuildContext context,
) {
  final l10n = AppLocalizations.of(context)!;
  return showEnjoyAlertDialog<SubtitleExportFormat>(
    context: context,
    title: Text(l10n.transcriptDownloadDialogTitle),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, format) in SubtitleExportFormat.values.indexed) ...[
          if (i > 0) SizedBox(height: EnjoyThemeTokens.of(context).space8),
          _formatOptionRow(context, format),
        ],
      ],
    ),
    actionsBuilder: (ctx) => [
      EnjoyButton.secondary(
        onPressed: () => Navigator.pop(ctx),
        child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
      ),
    ],
  );
}

Widget _formatOptionRow(BuildContext context, SubtitleExportFormat format) {
  final l10n = AppLocalizations.of(context)!;
  final (label, hint) = switch (format) {
    SubtitleExportFormat.srt => (
      l10n.transcriptDownloadFormatSrtLabel,
      l10n.transcriptDownloadFormatSrtHint,
    ),
    SubtitleExportFormat.vtt => (
      l10n.transcriptDownloadFormatVttLabel,
      l10n.transcriptDownloadFormatVttHint,
    ),
  };
  return EnjoyOptionRow(
    title: label,
    subtitle: hint,
    onTap: () => Navigator.pop(context, format),
  );
}
