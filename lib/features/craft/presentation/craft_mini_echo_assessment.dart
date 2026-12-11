/// Opens the full pronunciation-assessment surface for a Mini-Echo take,
/// reusing the player'\''s result dialog (score breakdown, per-word analysis,
/// take replay). Runs assessment on the retained take first when no stored
/// result exists yet.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkey_command.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_result_dialog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

Future<void> showCraftMiniEchoAssessment({
  required BuildContext context,
  required HotkeyRead read,
  required CraftEntryModel entry,
  String? initialSelectedWord,
  int? initialSelectedWordIndex,
}) async {
  final state = read(craftEntriesControllerProvider);
  var feedback = miniEchoFeedbackFor(state, entry);
  if (feedback?.detail == null) {
    final controller = read(craftEntriesControllerProvider.notifier);
    final assessed = await controller.assessRetainedTake(entry);
    if (!context.mounted) return;
    feedback = assessed ?? feedback;
  }
  final detail = feedback?.detail;
  if (detail == null) {
    final failure = read(craftEntriesControllerProvider).failure;
    if (context.mounted && failure == null) {
      AppNotice.info(
        context,
        AppLocalizations.of(context)!.assessmentNoResultSummary,
      );
    }
    return;
  }
  await showAssessmentResultDialog(
    context: context,
    assessment: detail,
    localeTag: entry.targetLanguage,
    recordingPath: feedback?.takePath,
    initialSelectedWord: initialSelectedWord,
    initialSelectedWordIndex: initialSelectedWordIndex,
  );
}

Future<void> showCraftMiniEchoAssessmentFromWidgetRef({
  required BuildContext context,
  required WidgetRef ref,
  required CraftEntryModel entry,
  String? initialSelectedWord,
  int? initialSelectedWordIndex,
}) => showCraftMiniEchoAssessment(
  context: context,
  read: ref.read,
  entry: entry,
  initialSelectedWord: initialSelectedWord,
  initialSelectedWordIndex: initialSelectedWordIndex,
);
