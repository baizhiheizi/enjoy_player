/// Decoded DOM sample from `YoutubeWebViewBridge.pollScript`.
library;

import 'dart:convert';

/// One decoded DOM sample from `YoutubeWebViewBridge.pollScript`.
///
/// `duration` is null when the element reports no finite duration yet.
typedef YoutubePollSample = ({
  Duration position,
  Duration? duration,
  bool paused,
  bool ended,
});

YoutubePollSample? decodeYoutubePollSample(Object? result) {
  if (result == null) return null;
  final Map<String, dynamic> json;
  try {
    json = jsonDecode(result.toString()) as Map<String, dynamic>;
  } on Object {
    return null;
  }

  final rawSeconds = json['t'];
  final rawState = json['s'];
  if (rawSeconds is! num || rawState is! num) return null;
  final state = rawState.toInt();
  const kStatePaused = 0;
  const kStatePlaying = 1;
  const kStateEnded = 2;
  if (state != kStatePaused && state != kStatePlaying && state != kStateEnded) {
    return null;
  }

  final position = Duration(
    milliseconds: (rawSeconds.toDouble() * 1000).round(),
  );
  final jsPaused = state == kStatePaused;
  final jsEnded = state == kStateEnded;

  Duration? newDuration;
  final rawDur = json['d'];
  final dur = rawDur is num ? rawDur.toDouble() : 0;
  if (dur > 0 && dur.isFinite) {
    newDuration = Duration(milliseconds: (dur * 1000).round());
  }

  return (
    position: position,
    duration: newDuration,
    paused: jsPaused,
    ended: jsEnded,
  );
}
