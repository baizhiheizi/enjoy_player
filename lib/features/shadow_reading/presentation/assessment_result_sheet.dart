/// Narrow-screen modal bottom sheet for the pronunciation assessment result.
///
/// Used when [MediaQuery.sizeOf].width is below the [EnjoyThemeTokens]
/// `breakpointRail`. The sheet is built around a [DraggableScrollableSheet]
/// with the standard [PaddedSheetDragHandle] and shares the body widget
/// with the wide [AssessmentResultDialog].
library;

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_result_body.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_result_header.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class AssessmentResultSheet extends ConsumerStatefulWidget {
  const AssessmentResultSheet({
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
  ConsumerState<AssessmentResultSheet> createState() =>
      _AssessmentResultSheetState();
}

class _AssessmentResultSheetState extends ConsumerState<AssessmentResultSheet> {
  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final nBest = widget.assessment.primaryNBest;
    final padH = t.space16 + t.space4;
    final bottomInset = MediaQuery.paddingOf(context).bottom + t.space24;

    return DraggableScrollableSheet(
      initialChildSize:
          (widget.initialSelectedWordIndex != null ||
              widget.initialSelectedWord != null)
          ? 0.78
          : 0.62,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      expand: false,
      builder: (ctx, scrollCtrl) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PaddedSheetDragHandle(),
            AssessmentResultHeader(
              takeNumber: widget.takeNumber,
              padding: EdgeInsetsDirectional.fromSTEB(
                padH,
                t.space4,
                t.space8,
                t.space4,
              ),
            ),
            Divider(height: 1, color: t.line),
            Expanded(
              child: nBest == null
                  ? Padding(
                      padding: EdgeInsets.all(padH),
                      child: Text(
                        l10n.assessmentNoResultSummary,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: t.ink2),
                      ),
                    )
                  : ListView(
                      controller: scrollCtrl,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        padH,
                        t.space12,
                        padH,
                        bottomInset,
                      ),
                      children: [
                        AssessmentResultBody(
                          nBest: nBest,
                          localeTag: widget.localeTag,
                          recordingPath: widget.recordingPath,
                          layoutCompact: true,
                          initialSelectedWord: widget.initialSelectedWord,
                          initialSelectedWordIndex:
                              widget.initialSelectedWordIndex,
                          onReassess: widget.onReassess,
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}
