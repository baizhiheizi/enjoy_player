/// Riverpod wiring for [RecordingPreviewPlayer].
library;

import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final recordingPreviewPlayerProvider = Provider<RecordingPreviewPlayback>((
  ref,
) {
  final player = RecordingPreviewPlayer(
    audioFocus: ref.read(audioFocusCoordinatorProvider),
  );
  ref.onDispose(player.dispose);
  return player;
});
