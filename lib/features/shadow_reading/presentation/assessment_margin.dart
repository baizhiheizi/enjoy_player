/// D3.8 (ADR-0093): pronunciation assessment in the player's side margin —
/// docked beside the content on wide player windows, a drawer below that
/// (see `player_margin.dart`), replacing the centered dialog. It hosts the same [AssessmentResultBody]
/// as the narrow sheet, so replay, re-assess and per-word analysis stay
/// available on every window size.
library;

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/player/application/player_margin_provider.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_margin.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_result_body.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Opens [assessment] in the side margin (wide player windows).
Future<void> showAssessmentMargin({
  required BuildContext context,
  required AzurePronunciationAssessmentResult assessment,
  String? localeTag,
  String? recordingPath,
  int? takeNumber,
  VoidCallback? onReassess,
}) {
  final l10n = AppLocalizations.of(context)!;
  final heading = takeNumber == null
      ? l10n.assessmentTitle
      : l10n.takeAssessmentTitle(takeNumber);
  return openPlayerMargin(
    context,
    PlayerMarginEntry(
      id: 'assessment:${recordingPath ?? assessment.hashCode}',
      label: heading,
      echoOnly: true,
      builder: (context, close) => AssessmentMarginPanel(
        assessment: assessment,
        localeTag: localeTag ?? kDefaultLearningLanguageTag,
        recordingPath: recordingPath,
        takeNumber: takeNumber,
        onReassess: onReassess,
        onClose: close,
      ),
    ),
  );
}

class AssessmentMarginPanel extends ConsumerWidget {
  const AssessmentMarginPanel({
    super.key,
    required this.assessment,
    required this.localeTag,
    this.recordingPath,
    this.takeNumber,
    this.onReassess,
    this.onClose,
  });

  final AzurePronunciationAssessmentResult assessment;
  final String localeTag;
  final String? recordingPath;

  /// Shows the board's `Take 3 · Assessment` heading when known.
  final int? takeNumber;
  final VoidCallback? onReassess;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final nBest = assessment.primaryNBest;
    final number = takeNumber;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlayerMarginHeader(
          title: number == null
              ? l10n.assessmentMarginOverline
              : l10n.takeAssessmentTitle(number),
          youVoice: true,
          onClose: onClose ?? () => Navigator.of(context).maybePop(),
        ),
        Divider(height: 1, thickness: 1, color: t.line),
        Expanded(
          child: nBest == null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l10n.assessmentNoResultSummary),
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(20, 14, 20, 28 + bottomInset),
                  children: [
                    AssessmentResultBody(
                      nBest: nBest,
                      localeTag: localeTag,
                      recordingPath: recordingPath,
                      layoutCompact: true,
                      onReassess: onReassess,
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
