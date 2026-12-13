/// On-device forced-alignment runner seam for Craft card audio.
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forced_alignment/forced_alignment.dart';

import 'package:enjoy_player/data/audio/pcm16k_mono.dart';
import 'package:enjoy_player/data/subtitle/alignment_word_entries.dart';
import 'package:enjoy_player/features/craft/application/craft_timeline_enricher.dart';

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
