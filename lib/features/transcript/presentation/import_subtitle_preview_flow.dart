/// Reads, decodes, and inspects a picked subtitle file for bilingual cues
/// before prompting the user with either the fast language dialog or the
/// bilingual split preview dialog.
library;

import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/data/subtitle/subtitle_preparation.dart';
import 'package:enjoy_player/features/transcript/presentation/import_subtitle_language_dialog.dart';
import 'package:enjoy_player/features/transcript/presentation/import_subtitle_preview_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  final prefs = ref.read(appPreferencesCtrlProvider).value;
  final learningLanguage = prefs?.effectiveLearningLanguage;
  final nativeLanguage = prefs?.effectiveNativeLanguage;

  final bytes = readBytes != null
      ? await readBytes(path)
      : await file.readAsBytes();
  final prepared = await prepareSubtitle(
    bytes,
    fileName: name,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  );

  if (!context.mounted) return null;
  final split = prepared.split;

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
      primaryLines: prepared.originalLines,
      encoding: prepared.encoding,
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
    encoding: prepared.encoding,
    singleTrackLines: prepared.originalLines,
    split: split,
    initialPrimaryLanguage: initialPrimary,
    initialSecondaryLanguage: initialSecondary,
  );
}
