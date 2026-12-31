import 'dart:typed_data';

import 'package:forced_alignment/src/alignment_isolate.dart';
import 'package:forced_alignment/src/alignment_segments_runner.dart';
import 'package:forced_alignment/src/constants.dart';
import 'package:forced_alignment/src/failures.dart';
import 'package:forced_alignment/src/language_map.dart';
import 'package:forced_alignment/src/outcome.dart';
import 'package:forced_alignment/src/request.dart';
import 'package:forced_alignment/src/synth/espeak_ffi.dart';
import 'package:forced_alignment/src/synth/espeak_synth_host.dart';
import 'package:forced_alignment/src/synth/spoken_reference.dart';
import 'package:forced_alignment/src/types.dart';
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';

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
  } on IsolateCrashed catch (e) {
    return AlignmentFailed(
      AlignmentFailure(
        reason: AlignmentFailureReason.internal,
        message: e.message,
      ),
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
    return mapAlignmentSynthError(e) ??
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
  final prepared = await prepareAlignSegmentCues(
    sourcePcm16k: sourcePcm16k,
    language: language,
    segments: segments,
    cancel: cancel,
    synthesizer: synthesizer,
  );
  final List<AlignCueSpec> cues;
  AlignmentFailureReason? lastCueFailure;
  switch (prepared) {
    case PreparedAlignCuesFailed(:final outcome):
      return outcome;
    case PreparedAlignCuesReady(
      cues: final readyCues,
      lastCueFailure: final initialFailure,
    ):
      cues = readyCues;
      lastCueFailure = initialFailure;
  }

  final successes = <TimelineEntry>[];
  if (cues.isNotEmpty) {
    // Bound total wall clock separately from the per-cue progress watchdog so
    // a wedged cue fails in ~30s instead of 30s * cues.length (hours).
    const maxBatchCap = Duration(minutes: 30);
    final totalTimeout = cueTimeout > maxBatchCap ? cueTimeout : maxBatchCap;
    try {
      final raw = await runAlignSegmentsJobInIsolate(
        job: AlignSegmentsIsolateJob(
          sourcePcm: sourcePcm16k,
          language: language,
          cues: cues,
        ),
        cancel: cancel,
        timeout: totalTimeout,
        perItemTimeout: cueTimeout,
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
    } on IsolateCrashed catch (e) {
      return AlignmentFailed(
        AlignmentFailure(
          reason: AlignmentFailureReason.internal,
          message: e.message,
        ),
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
