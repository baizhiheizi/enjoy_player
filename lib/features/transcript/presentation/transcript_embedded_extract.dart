/// Shared embedded-subtitle extraction for local video (sheet + empty state).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/features/transcript/application/transcript_embedded_extract_service.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Demuxes embedded subtitle streams via [TranscriptEmbeddedExtractService].
Future<void> runEmbeddedSubtitleExtract({
  required BuildContext context,
  required WidgetRef ref,
  required String mediaId,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final count = await ref
      .read(transcriptEmbeddedExtractServiceProvider)
      .extract(mediaId);
  if (!context.mounted) return;
  if (count == null) {
    AppNotice.error(context, l10n.subtitlesNoPlayableUri);
  } else if (count == 0) {
    AppNotice.warning(context, l10n.subtitlesExtractNoTracks);
  } else {
    AppNotice.success(context, l10n.subtitlesExtractedCount(count));
  }
}
