import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/recording_assessment_button.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/recording_assessment_flow.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_take_bits.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// `PopupMenuButton` value tokens for the takes menu — kept library-private.
const kShadowDeleteTakeToken = '__shadow_delete_current_take__';
const kShadowReassessTakeToken = '__shadow_reassess_current_take__';

/// Shared alert-dialog helper confirming deletion of the current take.
Future<void> confirmShadowDeleteTake({
  required BuildContext context,
  required ColorScheme scheme,
  required AppLocalizations l10n,
  required String takeSummary,
  required VoidCallback onConfirmed,
}) async {
  if (!context.mounted) return;
  final cancelLabel = MaterialLocalizations.of(context).cancelButtonLabel;
  final confirmed = await showEnjoyConfirmDialog(
    context: context,
    title: l10n.shadowRecordingDeleteConfirmTitle,
    message: l10n.shadowRecordingDeleteConfirmMessage(takeSummary),
    confirmLabel: l10n.shadowRecordingDelete,
    cancelLabel: cancelLabel,
    destructive: true,
  );
  if (confirmed == true && context.mounted) {
    onConfirmed();
  }
}

/// Takes toolbar: play/pause + assess + popup menu (take list, reassess,
/// delete). Extracted from `shadow_reading_panel.dart` — see issue #180.
class ShadowTakesToolbarActions extends ConsumerWidget {
  const ShadowTakesToolbarActions({
    required this.row,
    required this.list,
    required this.echoActive,
    required this.scheme,
    required this.tok,
    required this.l10n,
    required this.onPlayOrPause,
    required this.onDeleteCurrent,
    required this.onChooseTake,
    super.key,
  });

  final RecordingRow row;
  final List<RecordingRow> list;
  final bool echoActive;
  final ColorScheme scheme;
  final EnjoyThemeTokens tok;
  final AppLocalizations l10n;
  final VoidCallback onPlayOrPause;
  final VoidCallback onDeleteCurrent;
  final Future<void> Function(String id) onChooseTake;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final preview = ref.watch(recordingPreviewPlayerProvider);
    final lp = row.localPath;
    final abs = lp != null && lp.isNotEmpty
        ? (p.isAbsolute(lp) ? lp : File(lp).absolute.path)
        : null;
    final canPlay = echoActive && takeIsPlayable(row);

    final currentTakeNumber = takeNumberOf(list, row);
    final takeSummary =
        '${l10n.shadowRecordingTake} $currentTakeNumber · '
        '${takeDurationLabel(row)}';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        abs != null
            ? StreamBuilder<bool>(
                stream: preview.playing,
                initialData: false,
                builder: (context, playSnap) {
                  final playingThis =
                      (playSnap.data ?? false) && preview.loadedPath == abs;
                  return IconButton(
                    style: IconButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(44, 44),
                    ),
                    tooltip: takeSummary,
                    icon: Icon(
                      playingThis ? EnjoyIcons.pause : EnjoyIcons.play,
                    ),
                    onPressed: canPlay ? onPlayOrPause : null,
                  );
                },
              )
            : IconButton(
                style: IconButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(44, 44),
                ),
                tooltip: takeSummary,
                icon: const Icon(EnjoyIcons.play),
                onPressed: null,
              ),
        RecordingAssessmentButton(
          row: row,
          echoActive: echoActive,
          takeNumber: currentTakeNumber,
        ),
        PopupMenuButton<String>(
          tooltip: l10n.shadowRecordingChooseTake,
          onSelected: (value) {
            if (!echoActive) return;
            if (value == kShadowDeleteTakeToken) {
              unawaited(
                confirmShadowDeleteTake(
                  context: context,
                  scheme: scheme,
                  l10n: l10n,
                  takeSummary: takeSummary,
                  onConfirmed: onDeleteCurrent,
                ),
              );
              return;
            }
            if (value == kShadowReassessTakeToken) {
              unawaited(
                triggerRecordingAssessment(
                  context: context,
                  ref: ref,
                  l10n: l10n,
                  row: row,
                  marginWhenWide: true,
                  forceRun: true,
                  takeNumber: currentTakeNumber,
                ),
              );
              return;
            }
            unawaited(onChooseTake(value));
          },
          itemBuilder: (context) {
            return [
              for (var i = 0; i < list.length; i++)
                PopupMenuItem<String>(
                  value: list[i].id,
                  child: Builder(
                    builder: (ctx) {
                      final r = list[i];
                      final takeNumber = list.length - i;
                      final score = pronunciationScoreFromRecording(r);
                      return Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: r.id == row.id
                                ? Icon(
                                    EnjoyIcons.check,
                                    size: 20,
                                    color: scheme.primary,
                                  )
                                : const SizedBox.shrink(),
                          ),
                          Expanded(
                            child: Text(
                              '${l10n.shadowRecordingTake} $takeNumber · '
                              '${takeDurationLabel(r)}',
                            ),
                          ),
                          if (score != null)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 8,
                              ),
                              child: DecoratedBox(
                                decoration: ShapeDecoration(
                                  color: t.sunk,
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(
                                      t.radiusFull,
                                    ),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    '$score',
                                    style: enjoyMonoStyle(
                                      context,
                                      size: 12,
                                      weight: FontWeight.w600,
                                      color: t.ink2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              PopupMenuItem<String>(
                value: kShadowReassessTakeToken,
                enabled:
                    echoActive &&
                    row.assessmentJson != null &&
                    row.assessmentJson!.trim().isNotEmpty,
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Icon(
                        EnjoyIcons.refresh,
                        size: 20,
                        color: scheme.primary,
                      ),
                    ),
                    Expanded(child: Text(l10n.assessmentReassess)),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: kShadowDeleteTakeToken,
                enabled: echoActive,
                child: Builder(
                  builder: (ctx) {
                    final baseStyle = DefaultTextStyle.of(ctx).style;
                    final color = echoActive
                        ? scheme.error
                        : scheme.onSurface.withValues(alpha: 0.38);
                    return Row(
                      children: [
                        SizedBox(
                          width: 28,
                          child: Icon(
                            EnjoyIcons.delete,
                            size: 20,
                            color: color,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            l10n.shadowRecordingDelete,
                            style: baseStyle.copyWith(color: color),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ];
          },
          child: Padding(
            padding: EdgeInsets.all(tok.space4),
            child: Icon(EnjoyIcons.more, color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
