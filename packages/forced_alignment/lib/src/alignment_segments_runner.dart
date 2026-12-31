/// Cue slicing, validation, and spoken-reference synth assembly for
/// per-cue forced alignment.
library;

import 'dart:typed_data';

import 'package:forced_alignment/src/alignment_isolate.dart';
import 'package:forced_alignment/src/constants.dart';
import 'package:forced_alignment/src/failures.dart';
import 'package:forced_alignment/src/outcome.dart';
import 'package:forced_alignment/src/request.dart';
import 'package:forced_alignment/src/synth/espeak_ffi.dart';
import 'package:forced_alignment/src/synth/espeak_synth_host.dart';
import 'package:forced_alignment/src/synth/spoken_reference.dart';

typedef _PendingCue = ({
  Object? id,
  double startTime,
  double endTime,
  int startSample,
  int endSample,
  String text,
  bool needsRef,
});

/// Maps a [SpokenReferenceException] to an [AlignmentFailed] outcome, or
/// returns `null` for unrelated errors.
AlignmentFailed? mapAlignmentSynthError(Object error) {
  if (error is SpokenReferenceException) {
    return AlignmentFailed(error.toFailure());
  }
  return null;
}

bool _isFatalSynthFailure(AlignmentFailureReason reason) =>
    reason == AlignmentFailureReason.spokenReferenceUnavailable ||
    reason == AlignmentFailureReason.cancelled ||
    reason == AlignmentFailureReason.unsupportedLanguage;

sealed class PreparedAlignCues {
  const PreparedAlignCues();
}

final class PreparedAlignCuesReady extends PreparedAlignCues {
  const PreparedAlignCuesReady({
    required this.cues,
    required this.lastCueFailure,
  });

  final List<AlignCueSpec> cues;
  final AlignmentFailureReason? lastCueFailure;
}

final class PreparedAlignCuesFailed extends PreparedAlignCues {
  const PreparedAlignCuesFailed(this.outcome);

  final AlignmentFailed outcome;
}

/// Validates and slices [segments] against [sourcePcm16k], then synthesizes
/// spoken references for cues that require them.
Future<PreparedAlignCues> prepareAlignSegmentCues({
  required Float32List sourcePcm16k,
  required String language,
  required List<AlignmentSegment> segments,
  AlignmentCancelToken? cancel,
  SpokenReferenceSynthesizer? synthesizer,
}) async {
  final pendingCues = <_PendingCue>[];
  AlignmentFailureReason? lastCueFailure;
  var anyNeedsRef = false;

  for (final segment in segments) {
    if (cancel?.isCancelled ?? false) {
      return const PreparedAlignCuesFailed(
        AlignmentFailed(
          AlignmentFailure(reason: AlignmentFailureReason.cancelled),
        ),
      );
    }
    final text = segment.text;
    if (text.trim().isEmpty) {
      lastCueFailure = AlignmentFailureReason.blankText;
      continue;
    }
    final window = segment.endTime - segment.startTime;
    if (window < kMinAudioSeconds) {
      lastCueFailure = AlignmentFailureReason.tooShort;
      continue;
    }
    final startSample = (segment.startTime * kAlignmentSampleRate)
        .floor()
        .clamp(0, sourcePcm16k.length);
    final endSample = (segment.endTime * kAlignmentSampleRate).ceil().clamp(
      startSample,
      sourcePcm16k.length,
    );
    if (endSample - startSample < kAlignmentSampleRate) {
      lastCueFailure = AlignmentFailureReason.tooShort;
      continue;
    }
    final needsRef = tokenizeWords(text).isNotEmpty;
    if (needsRef) anyNeedsRef = true;
    pendingCues.add((
      id: segment.id,
      startTime: segment.startTime,
      endTime: segment.endTime,
      startSample: startSample,
      endSample: endSample,
      text: text,
      needsRef: needsRef,
    ));
  }

  if (pendingCues.isEmpty) {
    return PreparedAlignCuesReady(
      cues: const [],
      lastCueFailure: lastCueFailure,
    );
  }

  if (synthesizer == null && anyNeedsRef && !espeakFfiIsAvailable()) {
    return const PreparedAlignCuesFailed(
      AlignmentFailed(
        AlignmentFailure(
          reason: AlignmentFailureReason.spokenReferenceUnavailable,
          message: 'eSpeak-NG library or data unavailable',
        ),
      ),
    );
  }

  if (synthesizer == null) {
    return _assembleBatchSynthCues(
      pendingCues: pendingCues,
      language: language,
      cancel: cancel,
      initialLastCueFailure: lastCueFailure,
    );
  }

  return _assembleDirectSynthCues(
    pendingCues: pendingCues,
    language: language,
    synthesizer: synthesizer,
    cancel: cancel,
    initialLastCueFailure: lastCueFailure,
  );
}

Future<PreparedAlignCues> _assembleBatchSynthCues({
  required List<_PendingCue> pendingCues,
  required String language,
  required AlignmentCancelToken? cancel,
  required AlignmentFailureReason? initialLastCueFailure,
}) async {
  var lastCueFailure = initialLastCueFailure;
  final batchTexts = <String>[
    for (final cue in pendingCues)
      if (cue.needsRef) cue.text,
  ];
  late final List<Object> batchResults;
  try {
    batchResults = await EspeakSynthHost.synthesizeBatch(
      texts: batchTexts,
      language: language,
      cancel: cancel,
    );
  } catch (e) {
    return PreparedAlignCuesFailed(
      mapAlignmentSynthError(e) ??
          AlignmentFailed(
            AlignmentFailure(
              reason: AlignmentFailureReason.internal,
              message: e.toString(),
            ),
          ),
    );
  }

  final cues = <AlignCueSpec>[];
  var batchIdx = 0;
  for (final cue in pendingCues) {
    ReferenceAudio? reference;
    if (cue.needsRef) {
      if (batchIdx >= batchResults.length) {
        if (cancel?.isCancelled ?? false) {
          return const PreparedAlignCuesFailed(
            AlignmentFailed(
              AlignmentFailure(reason: AlignmentFailureReason.cancelled),
            ),
          );
        }
        lastCueFailure = AlignmentFailureReason.internal;
        continue;
      }
      final result = batchResults[batchIdx++];
      if (result is SpokenReferenceException) {
        final failure = result.toFailure();
        if (_isFatalSynthFailure(failure.reason)) {
          return PreparedAlignCuesFailed(AlignmentFailed(failure));
        }
        lastCueFailure = failure.reason;
        continue;
      }
      reference = result as ReferenceAudio;
    }
    cues.add(
      AlignCueSpec(
        id: cue.id,
        startTime: cue.startTime,
        endTime: cue.endTime,
        startSample: cue.startSample,
        endSample: cue.endSample,
        transcript: cue.text,
        reference: reference,
      ),
    );
  }

  return PreparedAlignCuesReady(cues: cues, lastCueFailure: lastCueFailure);
}

PreparedAlignCues _assembleDirectSynthCues({
  required List<_PendingCue> pendingCues,
  required String language,
  required SpokenReferenceSynthesizer synthesizer,
  required AlignmentCancelToken? cancel,
  required AlignmentFailureReason? initialLastCueFailure,
}) {
  var lastCueFailure = initialLastCueFailure;
  final cues = <AlignCueSpec>[];

  for (final cue in pendingCues) {
    if (cancel?.isCancelled ?? false) {
      return const PreparedAlignCuesFailed(
        AlignmentFailed(
          AlignmentFailure(reason: AlignmentFailureReason.cancelled),
        ),
      );
    }
    late final ReferenceAudio? reference;
    try {
      reference = cue.needsRef
          ? synthesizer.synthesize(text: cue.text, language: language)
          : null;
    } catch (e) {
      final mapped = mapAlignmentSynthError(e);
      if (mapped != null) {
        if (_isFatalSynthFailure(mapped.failure.reason)) {
          return PreparedAlignCuesFailed(mapped);
        }
        lastCueFailure = mapped.failure.reason;
        continue;
      }
      return PreparedAlignCuesFailed(
        AlignmentFailed(
          AlignmentFailure(
            reason: AlignmentFailureReason.internal,
            message: e.toString(),
          ),
        ),
      );
    }
    cues.add(
      AlignCueSpec(
        id: cue.id,
        startTime: cue.startTime,
        endTime: cue.endTime,
        startSample: cue.startSample,
        endSample: cue.endSample,
        transcript: cue.text,
        reference: reference,
      ),
    );
  }

  return PreparedAlignCuesReady(cues: cues, lastCueFailure: lastCueFailure);
}
