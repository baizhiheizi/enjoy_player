/// Reads, decodes, and inspects a picked subtitle file for bilingual cues
/// before prompting the user with either the fast language dialog or the
/// bilingual split preview dialog.
library;

import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/subtitle/bilingual_subtitle_splitter.dart';
import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:enjoy_player/data/subtitle/subtitle_parser.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';

import 'import_subtitle_language_dialog.dart';
import 'import_subtitle_preview_dialog.dart';

typedef SubtitleBytesReader = Future<Uint8List> Function(String path);

/// Inspects the picked file and collects confirmation via either the simple
/// language dialog (monolingual files) or the bilingual split preview dialog.
Future<SubtitleImportPlan?> prepareSubtitleImportPlan(
  BuildContext context,
  WidgetRef ref, {
  required String path,
  required String name,
  SubtitleBytesReader? readBytes,
}) async {
  final file = XFile(path, name: name);
  final bytes = readBytes != null
      ? await readBytes(path)
      : await file.readAsBytes();
  final decoded = await decodeSubtitleBytesGated(bytes);
  final lower = name.toLowerCase();
  final isAss = lower.endsWith('.ass') || lower.endsWith('.ssa');

  final prefs = ref.read(appPreferencesCtrlProvider).valueOrNull;
  final learningLanguage = prefs?.effectiveLearningLanguage;
  final nativeLanguage = prefs?.effectiveNativeLanguage;

  final List<TranscriptLine> singleLines;
  final BilingualSplitResult split;
  if (isAss) {
    final events = await SubtitleParserFacade.parseAssEventsGated(decoded.text);
    singleLines = [for (final event in events) event.toTranscriptLine()];
    split = await splitBilingualAssEventsGated(
      events,
      learningLanguage: learningLanguage,
      nativeLanguage: nativeLanguage,
    );
  } else {
    singleLines = await const SubtitleParserFacade().parseWithHintGated(
      decoded.text,
      fileName: name,
    );
    split = await splitBilingualLinesGated(
      singleLines,
      learningLanguage: learningLanguage,
      nativeLanguage: nativeLanguage,
    );
  }

  if (!context.mounted) return null;

  final fileHint = languageHintFromSubtitleFileName(name);
  if (!split.isBilingual) {
    final lang = await showImportSubtitleLanguageDialog(
      context,
      initialLanguage: fileHint,
    );
    if (lang == null) return null;
    final trimmed = lang.trim();
    if (trimmed.isEmpty) return null;
    return SubtitleImportPlan(
      primaryLanguage: trimmed,
      primaryLines: singleLines,
      encoding: decoded.encoding,
    );
  }

  final initialPrimary =
      split.detectedPrimaryLanguage ??
      (fileHint != 'und' ? fileHint : (learningLanguage ?? 'en'));
  final initialSecondary =
      split.detectedSecondaryLanguage ??
      (nativeLanguage != null && nativeLanguage != initialPrimary
          ? nativeLanguage
          : 'zh');

  return showImportSubtitlePreviewDialog(
    context,
    fileName: name,
    encoding: decoded.encoding,
    singleTrackLines: singleLines,
    split: split,
    initialPrimaryLanguage: initialPrimary,
    initialSecondaryLanguage: initialSecondary,
  );
}
