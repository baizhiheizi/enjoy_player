/// On-device forced-alignment runner seam and background aligner for Craft
/// card audio.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forced_alignment/forced_alignment.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/audio/pcm16k_mono.dart';
import 'package:enjoy_player/data/subtitle/alignment_word_entries.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/application/craft_timeline_enricher.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';

final _alignmentLog = logNamed('craft.playback');

typedef CraftEntryAlignFn =
    Future<List<Map<String, Object>>?> Function({
      required File audioFile,
      required String text,
      required String language,
    });

Future<List<Map<String, Object>>?> _defaultCraftEntryAligner({
  required File audioFile,
  required String text,
  required String language,
}) async {
  final alignLang = alignmentLanguageForCraft(language);
  if (alignLang == null) return null;
  final bytes = await audioFile.readAsBytes();
  final pcm = await decodeToPcm16kMono(bytes);
  if (pcm.isEmpty) return null;
  final durationSec = pcm.length / 16000.0;
  final outcome = await alignSegments(
    sourcePcm16k: pcm,
    language: alignLang,
    segments: [
      AlignmentSegment(text: text, startTime: 0, endTime: durationSec),
    ],
  );
  if (outcome case AlignmentSuccess(:final result)) {
    final words = alignmentWordEntries(result);
    return [
      for (final w in words)
        {
          'word': w.text,
          'startMs': (w.startTime * 1000).round(),
          'endMs': (w.endTime * 1000).round(),
          if (_collectPhones(w) case final phones when phones.isNotEmpty)
            'phones': phones,
        },
    ];
  }
  return null;
}

List<String> _collectPhones(TimelineEntry word) {
  return [for (final child in phoneEntriesOf(word)) child.text.trim()];
}

final craftEntryAlignmentRunnerProvider = Provider<CraftEntryAlignFn>(
  (ref) => _defaultCraftEntryAligner,
);

final class CraftEntryBackgroundAligner {
  CraftEntryBackgroundAligner({
    required this.env,
    required this._readAlignEntry,
  });

  final CraftSessionEnv env;
  final CraftEntryAlignFn Function() _readAlignEntry;
  final Set<String> _alignedThisSession = {};

  void clearSession() {
    _alignedThisSession.clear();
  }

  void maybeAlignInBackground(
    CraftEntryModel entry,
    File mp3File, {
    required bool Function() isCurrent,
  }) {
    final alignment = entry.alignmentJson;
    final needsPhoneBackfill =
        alignment != null &&
        !alignment.contains('"phones"') &&
        !_alignedThisSession.contains(entry.id);
    if (alignment == null || needsPhoneBackfill) {
      _alignedThisSession.add(entry.id);
      unawaited(
        _alignEntryAudioInBackground(entry, mp3File, isCurrent: isCurrent),
      );
    }
  }

  Future<void> _alignEntryAudioInBackground(
    CraftEntryModel entry,
    File mp3File, {
    required bool Function() isCurrent,
  }) async {
    if (!isCurrent()) {
      _alignedThisSession.remove(entry.id);
      return;
    }
    final text = entry.textForVariant(CraftVariant.natural);
    if (text.isEmpty) return;
    try {
      final words = await _readAlignEntry()(
        audioFile: mp3File,
        text: text,
        language: entry.targetLanguage,
      );
      if (!isCurrent()) {
        _alignedThisSession.remove(entry.id);
        return;
      }
      if (words == null) return;
      final payload = jsonEncode(words);
      await env.readDatabase().craftEntryDao.updateAlignmentJson(
        entry.id,
        payload,
      );
    } on Object catch (e, st) {
      _alignmentLog.fine('background alignment skipped: $e', e, st);
    }
  }
}
