/// User-initiated "Export the loop as a clip…" flow: delegates encoding to
/// [LoopClipExportService], then hands the clip over — save dialog on desktop,
/// share sheet on iOS / Android — the same split as the diagnostic report
/// export.
library;

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/file_share_export.dart';
import 'package:enjoy_player/features/player/application/loop_clip_export_runner.dart';
import 'package:enjoy_player/features/player/application/loop_clip_export_service.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

final _log = logNamed('LoopClipExportFlow');

/// Runs the export for [mediaId]'s active Echo loop and reports through
/// [AppNotice]. Never throws — every failure is surfaced as a notice.
Future<void> exportLoopAsClip(
  BuildContext context,
  WidgetRef ref,
  String mediaId,
) async {
  final l10n = AppLocalizations.of(context)!;
  try {
    final artifact = await ref
        .read(loopClipExportServiceProvider)
        .exportLoopClip(mediaId);
    if (artifact == null) {
      if (context.mounted) {
        AppNotice.error(context, l10n.playerMoreExportLoopClipFailed);
      }
      return;
    }

    try {
      if (!context.mounted) return;
      final outcome = await saveOrShareFile(
        sourcePath: artifact.writtenPath,
        fileName: artifact.fileName,
        mimeType: artifact.video ? 'video/mp4' : 'audio/mp4',
        dialogTitle: l10n.playerMoreExportLoopClip,
      );
      if (!context.mounted) return;
      switch (outcome) {
        case FileShareOutcome.shared:
        case FileShareOutcome.saved:
          AppNotice.success(context, l10n.playerMoreExportLoopClipSuccess);
        case FileShareOutcome.cancelled:
          break;
        case FileShareOutcome.failed:
          AppNotice.error(context, l10n.playerMoreExportLoopClipFailed);
      }
    } finally {
      try {
        await File(artifact.writtenPath).delete();
      } on Object catch (e) {
        _log.fine('loop clip temp cleanup failed: $e');
      }
    }
  } on LoopClipExportException catch (e, st) {
    _log.warning('loop clip export failed: $e', e, st);
    if (!context.mounted) return;
    AppNotice.error(
      context,
      e.reason == LoopClipExportFailureReason.ffmpegMissing
          ? l10n.playerMoreExportLoopClipFfmpegMissing
          : l10n.playerMoreExportLoopClipFailed,
    );
  } on Object catch (e, st) {
    _log.warning('loop clip export failed', e, st);
    if (!context.mounted) return;
    AppNotice.error(context, l10n.playerMoreExportLoopClipFailed);
  }
}
