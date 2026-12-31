/// Finer-grained playback position for the transport scrubber (vs transcript bucket).
library;

import 'package:enjoy_player/features/player/application/position_buckets.dart';
import 'package:enjoy_player/features/player/application/quantized_position.dart';
import 'package:enjoy_player/features/player/application/raw_engine_position_stream_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final transportSliderPositionProvider = StreamProvider<Duration>((ref) {
  final rawStream = ref.watch(rawEnginePositionStreamProvider);
  return quantizedPositionStream(
    rawStream,
    bucketMs: kPositionBucketScrubberMs,
  );
});
