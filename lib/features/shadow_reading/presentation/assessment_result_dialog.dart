/// Entry point for the assessment result presentation.
///
/// Picks between a wide [AssessmentResultDialog] and a narrow modal
/// [AssessmentResultSheet] based on the current [MediaQuery] width, then
/// forwards to the matching layout. The shared body widget
/// (`AssessmentResultBody`), the stateless subwidgets, and the error-message
/// helpers live in sibling files in this directory.
///
/// Ported from the web `AssessmentResultDialog`.
library;

import 'dart:math' as math;

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_result_body.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_result_header.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_result_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class _NoResultAlertDialog extends StatelessWidget {
  const _NoResultAlertDialog();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.assessmentTitle),
      content: Text(l10n.assessmentNoResultSummary),
      actions: [
        EnjoyButton.ghost(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}

/// Shows pronunciation assessment: [Dialog] when wide, modal bottom sheet when narrow.
///
/// Uses Enjoy modals (root navigator by default) so the result clears the
/// permanent player surface host on YouTube (ADR-0065).
///
/// Pass [recordingPath] (typically [RecordingRow.localPath]) to enable take
/// replay, karaoke highlight, and per-word clips.
Future<void> showAssessmentResultDialog({
  required BuildContext context,
  required AzurePronunciationAssessmentResult assessment,
  String? localeTag,
  String? recordingPath,
  String? initialSelectedWord,
  int? initialSelectedWordIndex,
  int? takeNumber,
  VoidCallback? onReassess,
}) {
  final nBest = assessment.primaryNBest;
  if (nBest == null) {
    return showEnjoyDialog<void>(
      context: context,
      builder: (_) => const _NoResultAlertDialog(),
    );
  }

  final resolvedLocale = localeTag ?? kDefaultLearningLanguageTag;
  final tokens = EnjoyThemeTokens.of(context);
  final wide = MediaQuery.sizeOf(context).width >= tokens.breakpointRail;
  if (wide) {
    return showEnjoyDialog<void>(
      context: context,
      builder: (ctx) => AssessmentResultDialog(
        assessment: assessment,
        localeTag: resolvedLocale,
        recordingPath: recordingPath,
        initialSelectedWord: initialSelectedWord,
        initialSelectedWordIndex: initialSelectedWordIndex,
        takeNumber: takeNumber,
        onReassess: onReassess == null
            ? null
            : () {
                Navigator.of(ctx).pop();
                onReassess();
              },
      ),
    );
  }
  return showEnjoySheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => AssessmentResultSheet(
      assessment: assessment,
      localeTag: resolvedLocale,
      recordingPath: recordingPath,
      initialSelectedWord: initialSelectedWord,
      initialSelectedWordIndex: initialSelectedWordIndex,
      takeNumber: takeNumber,
      onReassess: onReassess == null
          ? null
          : () {
              Navigator.of(ctx).pop();
              onReassess();
            },
    ),
  );
}

class AssessmentResultDialog extends ConsumerStatefulWidget {
  const AssessmentResultDialog({
    required this.assessment,
    required this.localeTag,
    this.recordingPath,
    this.initialSelectedWord,
    this.initialSelectedWordIndex,
    this.takeNumber,
    this.onReassess,
    super.key,
  });

  final AzurePronunciationAssessmentResult assessment;
  final String localeTag;
  final String? recordingPath;
  final String? initialSelectedWord;
  final int? initialSelectedWordIndex;
  final int? takeNumber;
  final VoidCallback? onReassess;

  @override
  ConsumerState<AssessmentResultDialog> createState() =>
      _AssessmentResultDialogState();
}

class _AssessmentResultDialogState
    extends ConsumerState<AssessmentResultDialog> {
  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);

    final nBest = widget.assessment.primaryNBest;
    if (nBest == null) {
      return const _NoResultAlertDialog();
    }

    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: math.min(640, MediaQuery.sizeOf(context).height * 0.88),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AssessmentResultHeader(
              takeNumber: widget.takeNumber,
              padding: EdgeInsetsDirectional.fromSTEB(
                t.space24,
                t.space12,
                t.space8,
                t.space4,
              ),
            ),
            Divider(height: 1, color: t.line),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: AssessmentResultBody(
                  nBest: nBest,
                  localeTag: widget.localeTag,
                  recordingPath: widget.recordingPath,
                  layoutCompact: false,
                  initialSelectedWord: widget.initialSelectedWord,
                  initialSelectedWordIndex: widget.initialSelectedWordIndex,
                  onReassess: widget.onReassess,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
