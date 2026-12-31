/// Text-only IPA labels from eSpeak (no source-audio alignment).
library;

import 'package:forced_alignment/src/failures.dart';
import 'package:forced_alignment/src/language_map.dart';
import 'package:forced_alignment/src/request.dart';
import 'package:forced_alignment/src/synth/espeak_ffi.dart';
import 'package:forced_alignment/src/synth/espeak_synth_host.dart';
import 'package:forced_alignment/src/synth/spoken_reference.dart';
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';

final _log = Logger('forced_alignment');

/// One token with IPA labels and no media-timeline clocks.
final class PhonemeWord {
  const PhonemeWord({required this.text, required this.phones});

  final String text;
  final List<String> phones;
}

/// Phonemize result for one caption line.
final class PhonemizeLineResult {
  const PhonemizeLineResult({required this.words});

  final List<PhonemeWord> words;
}

sealed class PhonemizeOutcome {
  const PhonemizeOutcome();
}

final class PhonemizeSuccess extends PhonemizeOutcome {
  const PhonemizeSuccess(this.lines);

  final List<PhonemizeLineResult> lines;
}

final class PhonemizeFailed extends PhonemizeOutcome {
  const PhonemizeFailed(this.failure);

  final AlignmentFailure failure;
}

/// Pronounces [texts] line-by-line via the spoken-reference synthesizer.
///
/// Discards reference PCM. Does not call [align] / [alignSegments].
Future<PhonemizeOutcome> phonemizeLines({
  required List<String> texts,
  required String language,
  AlignmentCancelToken? cancel,
  @visibleForTesting
  Future<ReferenceAudio> Function({
    required String text,
    required String language,
    AlignmentCancelToken? cancel,
  })?
  synthesize,
}) async {
  if (!isSupportedAlignmentLanguage(language)) {
    return const PhonemizeFailed(
      AlignmentFailure(reason: AlignmentFailureReason.unsupportedLanguage),
    );
  }
  if (texts.every((t) => tokenizeWords(t).isEmpty)) {
    return PhonemizeSuccess([
      for (final _ in texts) const PhonemizeLineResult(words: []),
    ]);
  }

  final out = <PhonemizeLineResult>[];
  var synthFailures = 0;
  if (synthesize == null) {
    if (cancel?.isCancelled ?? false) {
      return const PhonemizeFailed(
        AlignmentFailure(reason: AlignmentFailureReason.cancelled),
      );
    }
    if (!espeakFfiIsAvailable()) {
      _log.warning(
        'phonemize produced no words '
        '(espeak unavailable, lines=${texts.length})',
      );
      return const PhonemizeFailed(
        AlignmentFailure(
          reason: AlignmentFailureReason.spokenReferenceUnavailable,
        ),
      );
    }
    final batchTexts = <String>[];
    final hasTokens = List<bool>.filled(texts.length, false);
    for (var i = 0; i < texts.length; i++) {
      if (tokenizeWords(texts[i]).isNotEmpty) {
        hasTokens[i] = true;
        batchTexts.add(texts[i]);
      }
    }
    late final List<Object> batchResults;
    try {
      batchResults = await EspeakSynthHost.synthesizeBatch(
        texts: batchTexts,
        language: language,
        cancel: cancel,
        phonemesOnly: true,
      );
    } on SpokenReferenceException catch (e) {
      if (e.reason == AlignmentFailureReason.cancelled) {
        return PhonemizeFailed(e.toFailure());
      }
      _log.warning('phonemize batch failed: $e');
      return const PhonemizeFailed(
        AlignmentFailure(
          reason: AlignmentFailureReason.spokenReferenceUnavailable,
        ),
      );
    }
    var batchIdx = 0;
    for (var i = 0; i < texts.length; i++) {
      if (!hasTokens[i]) {
        out.add(const PhonemizeLineResult(words: []));
        continue;
      }
      if (batchIdx >= batchResults.length) {
        if (cancel?.isCancelled ?? false) {
          return const PhonemizeFailed(
            AlignmentFailure(reason: AlignmentFailureReason.cancelled),
          );
        }
        synthFailures++;
        out.add(const PhonemizeLineResult(words: []));
        continue;
      }
      final result = batchResults[batchIdx++];
      if (result is SpokenReferenceException) {
        if (result.reason == AlignmentFailureReason.cancelled) {
          return PhonemizeFailed(result.toFailure());
        }
        synthFailures++;
        _log.warning('phonemize skipped a line: $result');
        out.add(const PhonemizeLineResult(words: []));
        continue;
      }
      final audio = result as ReferenceAudio;
      out.add(_lineResultFromAudio(audio));
    }
  } else {
    for (final text in texts) {
      if (cancel?.isCancelled ?? false) {
        return const PhonemizeFailed(
          AlignmentFailure(reason: AlignmentFailureReason.cancelled),
        );
      }
      final tokens = tokenizeWords(text);
      if (tokens.isEmpty) {
        out.add(const PhonemizeLineResult(words: []));
        continue;
      }
      try {
        final audio = await synthesize(
          text: text,
          language: language,
          cancel: cancel,
        );
        out.add(_lineResultFromAudio(audio));
      } on SpokenReferenceException catch (e) {
        if (e.reason == AlignmentFailureReason.cancelled) {
          return PhonemizeFailed(e.toFailure());
        }
        synthFailures++;
        _log.warning('phonemize skipped a line: $e');
        out.add(const PhonemizeLineResult(words: []));
      }
    }
  }
  final anyWords = out.any((line) => line.words.isNotEmpty);
  if (!anyWords) {
    _log.warning(
      'phonemize produced no words '
      '(synthFailures=$synthFailures lines=${texts.length})',
    );
    return const PhonemizeFailed(
      AlignmentFailure(
        reason: AlignmentFailureReason.spokenReferenceUnavailable,
      ),
    );
  }
  return PhonemizeSuccess(out);
}

PhonemizeLineResult _lineResultFromAudio(ReferenceAudio audio) {
  return PhonemizeLineResult(
    words: [
      for (final word in audio.words)
        if (word.text.trim().isNotEmpty)
          PhonemeWord(
            text: word.text.trim(),
            phones: [
              for (final phone in word.phones)
                if (phone.phone.trim().isNotEmpty) phone.phone.trim(),
            ],
          ),
    ],
  );
}
