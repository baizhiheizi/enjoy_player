/// The full list of the loop's takes (canvas v30, D6.3): the player margin
/// on desktop, a bottom sheet on phones. Play, score or open the assessment,
/// delete (decision R2), and the pitch contour toggle.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/utils/sliver_key_index.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_margin.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_assessment_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/recording_assessment_button.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/recording_assessment_flow.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_take_bits.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_takes_toolbar_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ShadowTakesListPanel extends ConsumerWidget {
  const ShadowTakesListPanel({
    required this.query,
    required this.onClose,
    required this.onPlayOrPause,
    required this.onDelete,
    this.showPitchToggle = true,
    super.key,
  });

  final EchoRegionRecordingsQuery query;
  final VoidCallback onClose;
  final void Function(RecordingRow row) onPlayOrPause;
  final Future<void> Function(RecordingRow row) onDelete;
  final bool showPitchToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final selectedId = ref.watch(
      echoPracticeSessionProvider.select((s) => s.selectedTakeId),
    );
    final pitchOn = ref.watch(
      echoPracticeSessionProvider.select((s) => s.pitchContourVisible),
    );

    return Column(
      key: const ValueKey('takes-list-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlayerMarginHeader(
          title: isMobilePlatform
              ? l10n.takesMarginTitleTap
              : l10n.takesMarginTitleClick,
          youVoice: true,
          onClose: onClose,
        ),
        Flexible(
          child: StreamBuilder<List<RecordingRow>>(
            stream: ref.watch(echoRegionRecordingsProvider(query)),
            builder: (context, snap) {
              final takes = snap.data ?? const <RecordingRow>[];
              final selected = resolveSelectedTake(takes, selectedId);
              final itemCount = takes.length + (showPitchToggle ? 1 : 0);
              final lookupTakeIndex = sliverPrefixedIdLookup<RecordingRow>(
                items: takes,
                prefix: 'take-row-',
                idOf: (r) => r.id,
              );
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                itemCount: itemCount,
                findChildIndexCallback: (key) {
                  if (key is ValueKey<String> &&
                      key.value == 'takes-pitch-toggle-row') {
                    return showPitchToggle ? takes.length : null;
                  }
                  return lookupTakeIndex(key);
                },
                itemBuilder: (context, index) {
                  if (index >= takes.length) {
                    return Padding(
                      key: const ValueKey('takes-pitch-toggle-row'),
                      padding: const EdgeInsets.only(top: 12),
                      child: _PitchToggle(
                        on: pitchOn,
                        onTap: () => ref
                            .read(echoPracticeSessionProvider.notifier)
                            .togglePitchContour(),
                      ),
                    );
                  }
                  final row = takes[index];
                  return Padding(
                    key: ValueKey('take-row-${row.id}'),
                    padding: const EdgeInsets.only(bottom: 2),
                    child: _TakeListRow(
                      row: row,
                      number: takes.length - index,
                      selected: row.id == selected?.id,
                      onPlay: () {
                        ref
                            .read(echoPracticeSessionProvider.notifier)
                            .selectTake(row.id);
                        onPlayOrPause(row);
                      },
                      onDelete: () => onDelete(row),
                    ),
                  );
                },
              );
            },
          ),
        ),
        SizedBox(height: t.space4),
      ],
    );
  }
}

class _TakeListRow extends ConsumerWidget {
  const _TakeListRow({
    required this.row,
    required this.number,
    required this.selected,
    required this.onPlay,
    required this.onDelete,
  });

  final RecordingRow row;
  final int number;
  final bool selected;
  final VoidCallback onPlay;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;
    final score = pronunciationScoreFromRecording(row);
    final scoring = ref
        .watch(recordingAssessmentControllerProvider(row.id))
        .isRunning;
    final canScore = takeCanBeScored(ref, row);
    final duration = takeDurationLabel(row);

    void assess() => unawaited(
      triggerRecordingAssessment(
        context: context,
        ref: ref,
        l10n: l10n,
        row: row,
        marginWhenWide: true,
      ),
    );

    final Widget trailing;
    if (scoring) {
      trailing = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Text(
          l10n.assessmentScoring,
          style: tt.bodySmall?.copyWith(fontSize: 12.5, color: t.ink3),
        ),
      );
    } else if (score != null) {
      trailing = Tooltip(
        message: l10n.assessmentView,
        child: EnjoyPressable(
          key: ValueKey('take-score-${row.id}'),
          onTap: canScore ? assess : null,
          borderRadius: BorderRadius.circular(8),
          pressedScale: 0.96,
          child: Container(
            constraints: const BoxConstraints(minWidth: 40, minHeight: 28),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: t.sunk,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              '$score',
              style: enjoyMonoStyle(
                context,
                size: 13,
                weight: FontWeight.w600,
                color: t.ink,
              ),
            ),
          ),
        ),
      );
    } else if (canScore) {
      trailing = Tooltip(
        message: l10n.assessmentRun,
        child: EnjoyPressable(
          key: ValueKey('take-run-score-${row.id}'),
          onTap: assess,
          borderRadius: BorderRadius.circular(8),
          pressedScale: 0.96,
          child: Container(
            constraints: const BoxConstraints(minHeight: 28),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: t.sunk,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              l10n.assessmentScoreAction,
              style: tt.labelMedium?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: t.ink2,
              ),
            ),
          ),
        ),
      );
    } else {
      trailing = const SizedBox.shrink();
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsetsDirectional.fromSTEB(6, 4, 4, 4),
      decoration: ShapeDecoration(
        color: selected ? t.youSoft : Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? t.youLine : Colors.transparent),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: EnjoyPressable(
              key: ValueKey('take-play-${row.id}'),
              onTap: takeIsPlayable(row) ? onPlay : null,
              borderRadius: BorderRadius.circular(10),
              pressedScale: 1,
              semanticsLabel: l10n.takeNumbered(number),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: selected ? t.you : t.sunk,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: TakePlayGlyph(
                            row: row,
                            color: selected ? t.onYou : t.ink2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          l10n.takeNumbered(number),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.labelLarge?.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: t.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          duration,
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: enjoyMonoStyle(
                            context,
                            size: 12,
                            color: t.ink3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          trailing,
          IconButton(
            key: ValueKey('take-delete-${row.id}'),
            tooltip: l10n.shadowRecordingDelete,
            iconSize: 16,
            color: t.ink3,
            icon: const Icon(EnjoyIcons.delete),
            onPressed: () => confirmShadowDeleteTake(
              context: context,
              scheme: Theme.of(context).colorScheme,
              l10n: l10n,
              takeSummary: '${l10n.takeNumbered(number)} · $duration',
              onConfirmed: () => unawaited(onDelete()),
            ),
          ),
        ],
      ),
    );
  }
}

class _PitchToggle extends StatelessWidget {
  const _PitchToggle({required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final fg = on ? t.youInk : t.ink2;
    return EnjoyPressable(
      key: const ValueKey('takes-pitch-toggle'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      pressedScale: 0.99,
      selected: on,
      semanticsLabel: l10n.takesPitchOnLoop,
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: ShapeDecoration(
          color: on ? t.youSoft : Colors.transparent,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: t.line),
          ),
        ),
        child: Row(
          children: [
            Icon(EnjoyIcons.waveform, size: 18, color: fg),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.takesPitchOnLoop,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: fg,
                ),
              ),
            ),
            if (!isMobilePlatform) const EnjoyKeycap(label: 'P'),
          ],
        ),
      ),
    );
  }
}
