import 'package:enjoy_player/features/player/application/leave_player_session.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

PlaybackSession _session() {
  final now = DateTime.utc(2026, 1, 1);
  return PlaybackSession(
    mediaId: 'm1',
    dexieTargetType: 'Audio',
    mediaType: 'audio',
    mediaTitle: 't',
    durationSeconds: 10,
    currentTimeSeconds: 1,
    currentSegmentIndex: 0,
    language: 'en',
    startedAt: now,
    lastActiveAt: now,
  );
}

class _RecordingPlayerController extends PlayerController {
  _RecordingPlayerController(this._session);

  PlaybackSession? _session;
  var clearCalls = 0;

  @override
  PlaybackSession? build() => _session;

  @override
  Future<void> clear({bool keepVideoSurface = false}) async {
    clearCalls++;
    _session = null;
    state = null;
  }
}

class _EmptyVocabSession extends VocabularyReviewSession {
  @override
  ReviewSessionState build() => const ReviewSessionState(queue: []);
}

final _clearLiveSessionProbe = Provider<Future<void> Function()>(
  (ref) =>
      () => clearLivePlaybackSession(ref),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('clearLivePlaybackSession (Ref variant)', () {
    testWidgets('clears an off-route live session', (tester) async {
      final controller = _RecordingPlayerController(_session());
      final container = ProviderContainer(
        overrides: [
          playerControllerProvider.overrideWith(() => controller),
          vocabularyReviewSessionProvider.overrideWith(_EmptyVocabSession.new),
        ],
      );
      addTearDown(container.dispose);

      await container.read(_clearLiveSessionProbe)();
      expect(controller.clearCalls, 1);
    });

    testWidgets('skips a cleared session', (tester) async {
      final controller = _RecordingPlayerController(null);
      final container = ProviderContainer(
        overrides: [
          playerControllerProvider.overrideWith(() => controller),
          vocabularyReviewSessionProvider.overrideWith(_EmptyVocabSession.new),
        ],
      );
      addTearDown(container.dispose);

      await container.read(_clearLiveSessionProbe)();
      expect(controller.clearCalls, 0);
    });
  });
}
