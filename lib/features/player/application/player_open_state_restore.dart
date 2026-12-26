/// Restores persisted echo loop and dictation blur-mode state on media open.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/subtitle/transcript_cue_lookup.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/open_steps.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';

Future<void> restoreEchoAndBlurState(
  Ref ref, {
  required String mediaId,
  required EchoSessionRow? persisted,
  required int posMs,
  required bool restoreEcho,
  required bool Function() isStale,
}) async {
  final echoMode = ref.read(echoModeProvider.notifier);
  if (restoreEcho && persisted != null && persisted.echoActive) {
    echoMode.restoreFromSession(
      startLine: persisted.echoStartLine,
      endLine: persisted.echoEndLine,
      echoStartMs: persisted.echoStartMs ?? 0,
      echoEndMs: persisted.echoEndMs ?? 0,
    );
  } else {
    echoMode.deactivate();
  }
  final echoRestored = restoreEcho && persisted != null && persisted.echoActive;
  final blurToRestore = restoreEcho && !echoRestored
      ? (persisted?.blurActive ?? false)
      : false;
  ref
      .read(transcriptBlurModeProvider.notifier)
      .restoreFromSession(blurToRestore);
  if (!blurToRestore || !restoreEcho) return;

  final validPersistedEcho =
      persisted != null &&
      persisted.echoStartLine >= 0 &&
      persisted.echoEndLine >= persisted.echoStartLine &&
      (persisted.echoEndMs ?? 0) > (persisted.echoStartMs ?? 0);
  if (validPersistedEcho) {
    echoMode.restoreFromSession(
      startLine: persisted.echoStartLine,
      endLine: persisted.echoEndLine,
      echoStartMs: persisted.echoStartMs ?? 0,
      echoEndMs: persisted.echoEndMs ?? 0,
    );
    return;
  }

  final transcriptRepo = ref.read(transcriptRepositoryProvider);
  final rows = await transcriptRepo.transcriptRowsForMedia(mediaId);
  final lines = rows.isNotEmpty
      ? await transcriptRepo.linesForRowPreloaded(rows.first)
      : const <TranscriptLine>[];
  if (isStale()) {
    throw const OpenSupersededException('decode blur echo timeline');
  }
  if (lines.isEmpty) return;

  final posSec = posMs / 1000.0;
  final idx = indexOfActiveLine(lines, posSec);
  final safeIdx = idx >= 0 ? idx : 0;
  final line = lines[safeIdx];
  echoMode.restoreFromSession(
    startLine: safeIdx,
    endLine: safeIdx,
    echoStartMs: line.startMs,
    echoEndMs: line.startMs + line.durationMs,
  );
}
