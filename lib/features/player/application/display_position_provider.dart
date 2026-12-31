/// Quantized player position for transcript highlight + slider.
library;

import 'package:enjoy_player/features/player/application/position_buckets.dart';
import 'package:enjoy_player/features/player/application/quantized_position.dart';
import 'package:enjoy_player/features/player/application/raw_engine_position_stream_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'display_position_provider.g.dart';

@riverpod
Stream<Duration> displayPosition(Ref ref) {
  final rawStream = ref.watch(rawEnginePositionStreamProvider);
  return quantizedPositionStream(rawStream, bucketMs: kPositionBucketDisplayMs);
}
