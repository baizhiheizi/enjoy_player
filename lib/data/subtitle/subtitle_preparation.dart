import 'dart:typed_data';

import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:enjoy_player/data/subtitle/subtitle_parser.dart';
import 'package:enjoy_player/domain/subtitle/bilingual_subtitle_splitter.dart';
import 'package:enjoy_player/domain/transcript_line.dart';

final class PreparedSubtitle {
  PreparedSubtitle._(this.encoding, this.split, this._original);

  final SubtitleEncoding encoding;
  final BilingualSplitResult split;
  final List<TranscriptLine> Function() _original;
  late final List<TranscriptLine> originalLines = _original();
}

Future<PreparedSubtitle> prepareSubtitle(
  Uint8List bytes, {
  required String fileName,
  String? learningLanguage,
  String? nativeLanguage,
}) async {
  final decoded = await decodeSubtitleBytesGated(bytes);
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.ass') || lower.endsWith('.ssa')) {
    final events = await SubtitleParserFacade.parseAssEventsGated(decoded.text);
    final split = await splitBilingualAssEventsGated(
      events,
      learningLanguage: learningLanguage,
      nativeLanguage: nativeLanguage,
    );
    return PreparedSubtitle._(
      decoded.encoding,
      split,
      () => split.isBilingual
          ? [for (final event in events) event.toTranscriptLine()]
          : split.primaryLines,
    );
  }
  final lines = await const SubtitleParserFacade().parseWithHintGated(
    decoded.text,
    fileName: fileName,
  );
  final split = await splitBilingualLinesGated(
    lines,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  );
  return PreparedSubtitle._(decoded.encoding, split, () => lines);
}
