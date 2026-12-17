/// Shadow-reading hotkey commands (issue #719).
library;

import 'dart:async';

import 'package:enjoy_player/features/hotkeys/application/hotkey_command.dart';
import 'package:enjoy_player/features/hotkeys/application/shadow_reading_hotkey_policy.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_review_practice.dart';

/// Drives [EchoPracticeSession] from global shadow-reading shortcuts.
class ShadowReadingHotkeyCommand extends HotkeyCommand {
  const ShadowReadingHotkeyCommand(this.actionId, this.run);

  @override
  final String actionId;

  final void Function(EchoPracticeSession session) run;

  @override
  bool canExecute(HotkeyCtx ctx) {
    return shadowReadingBusHotkeysEnabled(
      hasPlayerSession: ctx.read(playerControllerProvider) != null,
      vocabularyEchoPracticeOpen:
          ctx.read(vocabularyReviewSessionProvider).practiceMode ==
          ReviewPracticeMode.echo,
    );
  }

  @override
  void execute(HotkeyCtx ctx) {
    run(ctx.read(echoPracticeSessionProvider.notifier));
  }
}

final List<HotkeyCommand> shadowReadingHotkeyCommands = [
  ShadowReadingHotkeyCommand(
    'player.toggleRecording',
    (session) => unawaited(session.toggleRecording()),
  ),
  ShadowReadingHotkeyCommand(
    'player.playRecording',
    (session) => unawaited(session.playOrPauseSelectedTake()),
  ),
  ShadowReadingHotkeyCommand(
    'player.togglePitchContour',
    (session) => session.togglePitchContour(),
  ),
  ShadowReadingHotkeyCommand(
    'player.toggleAssessment',
    (session) => session.requestAssessment(),
  ),
];
