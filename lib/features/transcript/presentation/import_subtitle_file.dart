/// The local-file subtitle import flow shared by the transcript empty state
/// and the subtitle track picker sheet.
library;

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_failure_reason.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

import '../application/transcript_repository_provider.dart';
import 'import_subtitle_preview_flow.dart';

/// Subtitle file types offered by the import picker (no leading dot).
const kSubtitleImportExtensions = <String>['srt', 'vtt', 'ass', 'ssa'];

/// Resolves the chosen subtitle file, or null when the user cancels or the
/// platform reports no readable path.
typedef SubtitleFilePick = Future<({String path, String name})?> Function();

/// Opens the subtitle import picker and returns the chosen file.
Future<({String path, String name})?> pickSubtitleFile() async {
  final pick = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: kSubtitleImportExtensions,
  );
  if (pick == null) return null;
  final path = pick.path;
  if (path == null) return null;
  return (path: path, name: pick.name);
}

/// Picks a local `.srt` / `.vtt` file, asks for its language, and imports it
/// as a transcript for [mediaId].
///
/// Every import surface reports the transcript-generation funnel
/// (`local_file`), so the empty state and the picker sheet stay attributable
/// to the same source.
Future<void> pickAndImportSubtitleFile(
  BuildContext context,
  WidgetRef ref,
  String mediaId, {
  SubtitleFilePick pickFile = pickSubtitleFile,
  SubtitleBytesReader? readBytes,
}) async {
  final picked = await pickFile();
  if (picked == null) return;
  if (!context.mounted) return;

  final plan = await prepareSubtitleImportPlan(
    context,
    ref,
    path: picked.path,
    name: picked.name,
    readBytes: readBytes,
  );
  if (plan == null) return;
  final trimmed = plan.primaryLanguage.trim();
  if (trimmed.isEmpty) return;

  final analytics = ref.read(analyticsProvider);
  final taskId = AnalyticsEvents.newTaskId();
  final stopwatch = Stopwatch()..start();
  analytics.capture(
    AnalyticsEvents.transcriptGenerationRequested,
    properties: AnalyticsEvents.transcriptRequested(
      source: AnalyticsEvents.sourceLocalFile,
      taskId: taskId,
    ),
  );
  try {
    if (plan.splitBilingual) {
      await ref
          .read(transcriptRepositoryProvider)
          .importSubtitleLines(
            mediaId: mediaId,
            primaryLines: plan.primaryLines,
            primaryLanguage: trimmed,
            primaryLabel: picked.name,
            secondaryLines: plan.secondaryLines,
            secondaryLanguage: plan.secondaryLanguage,
            secondaryLabel: picked.name,
          );
    } else {
      await ref
          .read(transcriptRepositoryProvider)
          .importSubtitle(
            mediaId: mediaId,
            file: XFile(picked.path, name: picked.name),
            language: trimmed,
          );
    }
  } on Object catch (e) {
    stopwatch.stop();
    analytics.capture(
      AnalyticsEvents.transcriptGenerationFailed,
      properties: AnalyticsEvents.transcriptFailed(
        source: AnalyticsEvents.sourceLocalFile,
        reason: analyticsFailureReasonFromObject(e),
        taskId: taskId,
        durationMs: stopwatch.elapsedMilliseconds,
      ),
    );
    rethrow;
  }
  stopwatch.stop();
  final elapsedMs = stopwatch.elapsedMilliseconds;
  analytics.capture(
    AnalyticsEvents.transcriptGenerationCompleted,
    properties: AnalyticsEvents.transcriptCompleted(
      source: AnalyticsEvents.sourceLocalFile,
      durationSeconds: stopwatch.elapsed.inSeconds,
      taskId: taskId,
      durationMs: elapsedMs,
      firstCueReadyMs: elapsedMs,
    ),
  );
  if (context.mounted) {
    AppNotice.success(
      context,
      AppLocalizations.of(context)!.importSubtitleSuccess,
    );
  }
}
