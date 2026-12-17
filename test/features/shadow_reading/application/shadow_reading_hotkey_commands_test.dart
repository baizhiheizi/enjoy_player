import 'package:enjoy_player/features/hotkeys/application/hotkey_command.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_reading_hotkey_commands.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_review_practice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePlayerController extends PlayerController {
  PlaybackSession? sessionOverride;

  @override
  PlaybackSession? build() => sessionOverride;
}

class _FakeVocabularyReviewSession extends VocabularyReviewSession {
  _FakeVocabularyReviewSession({ReviewSessionState? initial})
    : _seed = initial ?? const ReviewSessionState(queue: []);

  final ReviewSessionState _seed;

  @override
  ReviewSessionState build() => _seed;
}

class _SpyEchoPracticeSession extends EchoPracticeSession {
  var toggleRecordingCalls = 0;
  var playOrPauseSelectedCalls = 0;
  var togglePitchContourCalls = 0;
  var requestAssessmentCalls = 0;

  @override
  EchoPracticeSessionState build() => const EchoPracticeSessionState();

  @override
  Future<void> toggleRecording() async {
    toggleRecordingCalls++;
  }

  @override
  Future<void> playOrPauseSelectedTake() async {
    playOrPauseSelectedCalls++;
  }

  @override
  void togglePitchContour() {
    togglePitchContourCalls++;
  }

  @override
  void requestAssessment() {
    requestAssessmentCalls++;
  }
}

PlaybackSession _videoSession() => PlaybackSession(
  mediaId: 'm1',
  dexieTargetType: 'Video',
  mediaType: 'video',
  mediaTitle: 'Test',
  durationSeconds: 60,
  currentTimeSeconds: 0,
  currentSegmentIndex: 0,
  language: 'en',
  startedAt: DateTime(2026),
  lastActiveAt: DateTime(2026),
);

void main() {
  test('registry maps the four commands in dispatch order', () {
    expect(shadowReadingHotkeyCommands.map((c) => c.actionId).toList(), [
      'player.toggleRecording',
      'player.playRecording',
      'player.togglePitchContour',
      'player.toggleAssessment',
    ]);
  });

  ({ProviderContainer container, _SpyEchoPracticeSession session}) harness({
    PlaybackSession? session,
    ReviewSessionState? vocabState,
  }) {
    final spy = _SpyEchoPracticeSession();
    final container = ProviderContainer(
      overrides: [
        echoPracticeSessionProvider.overrideWith(() => spy),
        playerControllerProvider.overrideWith(
          () => _FakePlayerController()..sessionOverride = session,
        ),
        vocabularyReviewSessionProvider.overrideWith(
          () => _FakeVocabularyReviewSession(initial: vocabState),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(echoPracticeSessionProvider.notifier);
    return (container: container, session: spy);
  }

  HotkeyCommand commandFor(String actionId) =>
      shadowReadingHotkeyCommands.where((c) => c.actionId == actionId).first;

  group('with an active player session', () {
    test('toggleRecording invokes session.toggleRecording', () {
      final h = harness(session: _videoSession());
      commandFor(
        'player.toggleRecording',
      ).execute(HotkeyCtx(read: h.container.read, listenerContext: null));
      expect(h.session.toggleRecordingCalls, 1);
    });

    test('playRecording invokes session.playOrPauseSelectedTake', () {
      final h = harness(session: _videoSession());
      commandFor(
        'player.playRecording',
      ).execute(HotkeyCtx(read: h.container.read, listenerContext: null));
      expect(h.session.playOrPauseSelectedCalls, 1);
    });

    test('togglePitchContour invokes session.togglePitchContour', () {
      final h = harness(session: _videoSession());
      commandFor(
        'player.togglePitchContour',
      ).execute(HotkeyCtx(read: h.container.read, listenerContext: null));
      expect(h.session.togglePitchContourCalls, 1);
    });

    test('toggleAssessment invokes session.requestAssessment', () {
      final h = harness(session: _videoSession());
      commandFor(
        'player.toggleAssessment',
      ).execute(HotkeyCtx(read: h.container.read, listenerContext: null));
      expect(h.session.requestAssessmentCalls, 1);
    });
  });

  group('gates', () {
    test('echo practice without a player session still dispatches', () {
      final h = harness(
        vocabState: const ReviewSessionState(
          queue: [],
          practicePhase: ReviewPracticePhase.echo,
        ),
      );
      final ctx = HotkeyCtx(read: h.container.read, listenerContext: null);
      final command = commandFor('player.toggleRecording');
      expect(command.canExecute(ctx), isTrue);
      command.execute(ctx);
      expect(h.session.toggleRecordingCalls, 1);
    });

    test('no session and no echo practice → canExecute false', () {
      final h = harness();
      final ctx = HotkeyCtx(read: h.container.read, listenerContext: null);
      for (final command in shadowReadingHotkeyCommands) {
        expect(command.canExecute(ctx), isFalse, reason: command.actionId);
      }
      expect(h.session.toggleRecordingCalls, 0);
      expect(h.session.playOrPauseSelectedCalls, 0);
      expect(h.session.togglePitchContourCalls, 0);
      expect(h.session.requestAssessmentCalls, 0);
    });
  });
}
