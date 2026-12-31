import 'dart:typed_data';

import 'package:forced_alignment/src/constants.dart';
import 'package:forced_alignment/src/dtw/windowed_dtw.dart';
import 'package:forced_alignment/src/failures.dart';
import 'package:forced_alignment/src/mfcc/mfcc_extractor.dart';
import 'package:forced_alignment/src/synth/spoken_reference.dart';
import 'package:forced_alignment/src/types.dart';

/// Pure DSP body: spoken reference, MFCC both sides, DTW, remap events.
///
/// Returns [AlignmentResult] or [AlignmentFailure]. Does not stretch the
/// reference to the source duration.
Object runAlignPipeline({
  required Float32List sourcePcm,
  required String transcript,
  required String language,
  double timeOffset = 0,
  ReferenceAudio? reference,
}) {
  final duration = sourcePcm.length / kAlignmentSampleRate;
  if (tokenizeWords(transcript).isEmpty) {
    return AlignmentResult(
      timeline: [
        TimelineEntry(
          type: TimelineEntryType.segment,
          text: transcript,
          startTime: timeOffset,
          endTime: timeOffset + duration,
          timeline: const [],
        ),
      ],
      wordTimeline: const [],
      transcript: transcript,
      language: language,
      durationSeconds: duration,
    );
  }

  final spoken = reference;
  if (spoken == null) {
    return const AlignmentFailure(
      reason: AlignmentFailureReason.spokenReferenceUnavailable,
      message: 'spoken reference must be built before DTW',
    );
  }

  const includePhones = true;
  const preset = kMfccPresetMedium;
  final hop = preset.windowStride / kAlignmentSampleRate;
  final scratch = MfccScratch(preset.fftSize);
  final refFrames = extractMfccFrames(spoken.pcm, preset, scratch: scratch);
  final srcFrames = extractMfccFrames(sourcePcm, preset, scratch: scratch);
  final frameMap = mapReferenceFramesToSource(
    refFrames,
    srcFrames,
    windowPct: kSakoeChibaWindowPct,
    maxDriftFrames: (kSakoeChibaMaxDriftSeconds / preset.hopSeconds).round(),
  );

  double mapTime(double refTime) {
    if (frameMap.isEmpty) return timeOffset + refTime;
    final refFrame = (refTime / hop).round().clamp(0, frameMap.length - 1);
    final srcFrame = frameMap[refFrame].clamp(0, srcFrames.frameCount - 1);
    return timeOffset + srcFrame * hop;
  }

  final wordEntries = <TimelineEntry>[];
  for (final word in spoken.words) {
    final start = mapTime(word.startTime);
    var end = mapTime(word.endTime);
    if (end < start) end = start;
    List<TimelineEntry>? phones;
    if (includePhones && word.phones.isNotEmpty) {
      phones = [
        for (final phone in word.phones)
          () {
            final phoneStart = mapTime(phone.startTime);
            return TimelineEntry(
              type: TimelineEntryType.phone,
              text: phone.phone,
              startTime: phoneStart,
              endTime: _atLeast(mapTime(phone.endTime), phoneStart),
            );
          }(),
      ];
    }
    wordEntries.add(
      TimelineEntry(
        type: TimelineEntryType.word,
        text: word.text,
        startTime: start,
        endTime: end,
        timeline: phones,
      ),
    );
  }

  final segment = TimelineEntry(
    type: TimelineEntryType.segment,
    text: transcript,
    startTime: timeOffset,
    endTime: timeOffset + duration,
    timeline: wordEntries,
  );

  return AlignmentResult(
    timeline: [segment],
    wordTimeline: wordEntries,
    transcript: transcript,
    language: language,
    durationSeconds: duration,
  );
}

double _atLeast(double value, double min) => value < min ? min : value;
