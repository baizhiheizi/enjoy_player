import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:meta/meta.dart';

import 'alignment_isolate.dart';
import 'constants.dart';
import 'failures.dart';
import 'language_map.dart';
import 'outcome.dart';
import 'request.dart';
import 'synth/espeak_ffi.dart';
import 'synth/espeak_synth_host.dart';
import 'synth/spoken_reference.dart';
import 'types.dart';

final _log = Logger('forced_alignment');

double _durationSeconds(Float32List pcm) => pcm.length / kAlignmentSampleRate;

AlignmentFailed? _validateWholeClip(Float32List pcm, String transcript) {
  if (pcm.isEmpty) {
    return const AlignmentFailed(
      AlignmentFailure(reason: AlignmentFailureReason.audioUnavailable),
    );
  }
  final seconds = _durationSeconds(pcm);
  if (seconds < kMinAudioSeconds) {
    return const AlignmentFailed(
      AlignmentFailure(reason: AlignmentFailureReason.tooShort),
    );
  }
  if (seconds > kMaxWholeClipSeconds) {
    return const AlignmentFailed(
      AlignmentFailure(reason: AlignmentFailureReason.wholeClipTooLong),
    );
  }
  if (transcript.trim().isEmpty) {
    return const AlignmentFailed(
      AlignmentFailure(reason: AlignmentFailureReason.blankText),
    );
  }
  return null;
}

AlignmentFailed? _validateLanguage(String language) {
  if (!isSupportedAlignmentLanguage(language)) {
    return const AlignmentFailed(
      AlignmentFailure(reason: AlignmentFailureReason.unsupportedLanguage),
    );
  }
  return null;
}

Future<AlignmentOutcome> _runJob({
  required AlignIsolateJob job,
  required Duration timeout,
  AlignmentCancelToken? cancel,
}) async {
  if (cancel?.isCancelled ?? false) {
    return const AlignmentFailed(
      AlignmentFailure(reason: AlignmentFailureReason.cancelled),
    );
  }
  try {
    final raw = await runAlignJobInIsolate(
      job: job,
      cancel: cancel,
      timeout: timeout,
    );
    if (cancel?.isCancelled ?? false) {
      return const AlignmentFailed(
        AlignmentFailure(reason: AlignmentFailureReason.cancelled),
      );
    }
    if (raw is AlignmentFailure) {
      return AlignmentFailed(raw);
    }
    if (raw is AlignmentResult) {
      return AlignmentSuccess(raw);
    }
    return AlignmentFailed(
      AlignmentFailure(
        reason: AlignmentFailureReason.internal,
        message: 'unexpected isolate payload ${raw.runtimeType}',
      ),
    );
  } on IsolateTimeout {
    return const AlignmentFailed(
      AlignmentFailure(reason: AlignmentFailureReason.timedOut),
    );
  } on IsolateCancelled {
    return const AlignmentFailed(
      AlignmentFailure(reason: AlignmentFailureReason.cancelled),
    );
  } catch (e, st) {
    _log.warning('alignment job failed', e, st);
    return AlignmentFailed(
      AlignmentFailure(
        reason: AlignmentFailureReason.internal,
        message: e.toString(),
      ),
    );
  }
}

Future<ReferenceAudio?> _prebuildReference({
  required String transcript,
  required String language,
  SpokenReferenceSynthesizer? synthesizer,
  AlignmentCancelToken? cancel,
}) async {
  if (tokenizeWords(transcript).isEmpty) return null;
  if (synthesizer != null) {
    return synthesizer.synthesize(text: transcript, language: language);
  }
  return EspeakSynthHost.synthesize(
    text: transcript,
    language: language,
    cancel: cancel,
  );
}

AlignmentFailed? _mapSynthError(Object error) {
  if (error is SpokenReferenceException) {
    return AlignmentFailed(error.toFailure());
  }
  return null;
}

/// Whole-clip alignment. Source PCM must be 16 kHz mono Float32.
///
/// Omit [synthesizer] for production eSpeak-NG (fail-closed if unavailable).
Future<AlignmentOutcome> align({
  required Float32List sourcePcm16k,
  required String transcript,
  required String language,
  Duration? timeout,
  AlignmentCancelToken? cancel,
  double timeOffset = 0,
  @visibleForTesting SpokenReferenceSynthesizer? synthesizer,
}) async {
  final langFail = _validateLanguage(language);
  if (langFail != null) return langFail;
  final fail = _validateWholeClip(sourcePcm16k, transcript);
  if (fail != null) return fail;
  if (synthesizer == null &&
      tokenizeWords(transcript).isNotEmpty &&
      !espeakFfiIsAvailable()) {
    return const AlignmentFailed(
      AlignmentFailure(
        reason: AlignmentFailureReason.spokenReferenceUnavailable,
        message: 'eSpeak-NG library or data unavailable',
      ),
    );
  }
  late final ReferenceAudio? reference;
  try {
    reference = await _prebuildReference(
      transcript: transcript,
      language: language,
      synthesizer: synthesizer,
      cancel: cancel,
    );
  } catch (e) {
    return _mapSynthError(e) ??
        AlignmentFailed(
          AlignmentFailure(
            reason: AlignmentFailureReason.internal,
            message: e.toString(),
          ),
        );
  }
  return _runJob(
    job: AlignIsolateJob(
      sourcePcm: sourcePcm16k,
      transcript: transcript,
      language: language,
      timeOffset: timeOffset,
      reference: reference,
    ),
    timeout: timeout ?? kDefaultWholeClipTimeout,
    cancel: cancel,
  );
}

/// Per-cue alignment. Multi-minute PCM is valid; each cue is sliced locally.
Future<AlignmentOutcome> alignSegments({
  required Float32List sourcePcm16k,
  required String language,
  required List<AlignmentSegment> segments,
  Duration? timeout,
  AlignmentCancelToken? cancel,
  @visibleForTesting SpokenReferenceSynthesizer? synthesizer,
}) async {
  final langFail = _validateLanguage(language);
  if (langFail != null) return langFail;
  if (sourcePcm16k.isEmpty) {
    return const AlignmentFailed(
      AlignmentFailure(reason: AlignmentFailureReason.audioUnavailable),
    );
  }
  if (segments.isEmpty) {
    return const AlignmentFailed(
      AlignmentFailure(reason: AlignmentFailureReason.blankText),
    );
  }

  final cueTimeout = timeout ?? kDefaultPerCueTimeout;
  final pendingCues =
      <
        ({
          Object? id,
          double startTime,
          double endTime,
          int startSample,
          int endSample,
          String text,
          bool needsRef,
        })
      >[];
  AlignmentFailureReason? lastCueFailure;
  var anyNeedsRef = false;

  for (final segment in segments) {
    if (cancel?.isCancelled ?? false) {
      return const AlignmentFailed(
        AlignmentFailure(reason: AlignmentFailureReason.cancelled),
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

  final cues = <AlignCueSpec>[];
  if (pendingCues.isNotEmpty) {
    if (synthesizer == null && anyNeedsRef && !espeakFfiIsAvailable()) {
      return const AlignmentFailed(
        AlignmentFailure(
          reason: AlignmentFailureReason.spokenReferenceUnavailable,
          message: 'eSpeak-NG library or data unavailable',
        ),
      );
    }

    if (synthesizer == null) {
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
        return _mapSynthError(e) ??
            AlignmentFailed(
              AlignmentFailure(
                reason: AlignmentFailureReason.internal,
                message: e.toString(),
              ),
            );
      }
      var batchIdx = 0;
      for (final cue in pendingCues) {
        ReferenceAudio? reference;
        if (cue.needsRef) {
          if (batchIdx >= batchResults.length) {
            if (cancel?.isCancelled ?? false) {
              return const AlignmentFailed(
                AlignmentFailure(reason: AlignmentFailureReason.cancelled),
              );
            }
            lastCueFailure = AlignmentFailureReason.internal;
            continue;
          }
          final result = batchResults[batchIdx++];
          if (result is SpokenReferenceException) {
            final failure = result.toFailure();
            if (failure.reason ==
                    AlignmentFailureReason.spokenReferenceUnavailable ||
                failure.reason == AlignmentFailureReason.cancelled ||
                failure.reason == AlignmentFailureReason.unsupportedLanguage) {
              return AlignmentFailed(failure);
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
    } else {
      for (final cue in pendingCues) {
        if (cancel?.isCancelled ?? false) {
          return const AlignmentFailed(
            AlignmentFailure(reason: AlignmentFailureReason.cancelled),
          );
        }
        late final ReferenceAudio? reference;
        try {
          reference = cue.needsRef
              ? synthesizer.synthesize(text: cue.text, language: language)
              : null;
        } catch (e) {
          final mapped = _mapSynthError(e);
          if (mapped != null) {
            if (mapped.failure.reason ==
                    AlignmentFailureReason.spokenReferenceUnavailable ||
                mapped.failure.reason == AlignmentFailureReason.cancelled ||
                mapped.failure.reason ==
                    AlignmentFailureReason.unsupportedLanguage) {
              return mapped;
            }
            lastCueFailure = mapped.failure.reason;
            continue;
          }
          return AlignmentFailed(
            AlignmentFailure(
              reason: AlignmentFailureReason.internal,
              message: e.toString(),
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
    }
  }

  final successes = <TimelineEntry>[];
  if (cues.isNotEmpty) {
    final batchTimeout = Duration(
      milliseconds: cueTimeout.inMilliseconds * cues.length,
    );
    try {
      final raw = await runAlignSegmentsJobInIsolate(
        job: AlignSegmentsIsolateJob(
          sourcePcm: sourcePcm16k,
          language: language,
          cues: cues,
        ),
        cancel: cancel,
        timeout: batchTimeout,
      );
      if (cancel?.isCancelled ?? false) {
        return const AlignmentFailed(
          AlignmentFailure(reason: AlignmentFailureReason.cancelled),
        );
      }
      if (raw is! AlignSegmentsIsolateResult) {
        return AlignmentFailed(
          AlignmentFailure(
            reason: AlignmentFailureReason.internal,
            message: 'unexpected isolate payload ${raw.runtimeType}',
          ),
        );
      }
      if (raw.criticalFailure != null) {
        return AlignmentFailed(raw.criticalFailure!);
      }
      successes.addAll(raw.timeline);
      lastCueFailure = raw.lastCueFailure ?? lastCueFailure;
    } on IsolateTimeout {
      return const AlignmentFailed(
        AlignmentFailure(reason: AlignmentFailureReason.timedOut),
      );
    } on IsolateCancelled {
      return const AlignmentFailed(
        AlignmentFailure(reason: AlignmentFailureReason.cancelled),
      );
    } catch (e, st) {
      _log.warning('alignment segments job failed', e, st);
      return AlignmentFailed(
        AlignmentFailure(
          reason: AlignmentFailureReason.internal,
          message: e.toString(),
        ),
      );
    }
  }

  if (successes.isEmpty) {
    return AlignmentFailed(
      AlignmentFailure(
        reason: lastCueFailure ?? AlignmentFailureReason.internal,
      ),
    );
  }

  final words = [
    for (final seg in successes)
      ...?seg.timeline?.where((e) => e.type == TimelineEntryType.word),
  ];
  final joined = successes.map((e) => e.text).join(' ');
  return AlignmentSuccess(
    AlignmentResult(
      timeline: successes,
      wordTimeline: words,
      transcript: joined,
      language: language,
      durationSeconds: _durationSeconds(sourcePcm16k),
    ),
  );
}
