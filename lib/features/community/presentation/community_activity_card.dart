/// Community activity / active learners (signed-in home dashboard).
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/core/utils/time_format.dart';
import 'package:enjoy_player/features/community/application/active_users_provider.dart';
import 'package:enjoy_player/features/community/domain/active_user.dart';
import 'package:enjoy_player/features/community/presentation/community_activity_avatars.dart';
import 'package:enjoy_player/features/community/presentation/community_activity_bodies.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class CommunityActivityCard extends ConsumerWidget {
  const CommunityActivityCard({
    super.key,
    this.outerPadding,
    this.containedInParentCard = false,
  });

  /// When null, applies default bottom spacing. Use [EdgeInsets.zero] when embedded in a grid.
  final EdgeInsetsGeometry? outerPadding;

  /// When true, omits the outer [Card] (parent supplies chrome, e.g. mobile insight strip).
  final bool containedInParentCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activeUsersProvider);
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final outer = containedInParentCard
        ? EdgeInsets.zero
        : (outerPadding ?? EdgeInsets.only(bottom: t.space24));

    return async.when(
      skipLoadingOnReload: true,
      data: (data) {
        if (data == null) return const SizedBox.shrink();

        return _wrapChrome(
          outer: outer,
          containedInParentCard: containedInParentCard,
          compact: compact,
          t: t,
          semanticsLabel: _semanticsLabel(context, data),
          child: SummaryBody(data: data, t: t, cs: cs),
        );
      },
      loading: () => _wrapChrome(
        outer: outer,
        containedInParentCard: containedInParentCard,
        compact: compact,
        t: t,
        semanticsLabel: AppLocalizations.of(context)!.communityActivity,
        child: _LoadingInner(t: t),
      ),
      error: (e, _) => _wrapChrome(
        outer: outer,
        containedInParentCard: containedInParentCard,
        compact: compact,
        t: t,
        semanticsLabel: AppLocalizations.of(context)!.communityActivity,
        child: _ErrorInner(
          t: t,
          cs: cs,
          onRetry: () => ref.invalidate(activeUsersProvider),
        ),
      ),
    );
  }

  String _semanticsLabel(BuildContext context, ActiveUsersResponse data) {
    final l10n = AppLocalizations.of(context)!;
    final hasToday =
        data.recordingsCountToday != null ||
        data.recordingsDurationToday != null;
    if (hasToday) {
      final parts = <String>[l10n.communityActivity];
      if (data.recordingsCountToday != null) {
        parts.add('${data.recordingsCountToday} ${l10n.homeRecordingsToday}');
      }
      if (data.recordingsDurationToday != null) {
        parts.add(
          '${formatPracticeDurationMs(data.recordingsDurationToday!)} ${l10n.homePracticeTime}',
        );
      }
      return parts.join(', ');
    }
    return '${l10n.communityActivity}, ${data.count}';
  }
}

Widget _wrapChrome({
  required EdgeInsetsGeometry outer,
  required bool containedInParentCard,
  required bool compact,
  required EnjoyThemeTokens t,
  required String semanticsLabel,
  required Widget child,
}) {
  final pad = EdgeInsets.all(compact ? t.space16 : t.space20);
  final body = Semantics(
    label: semanticsLabel,
    child: Padding(padding: pad, child: child),
  );

  if (containedInParentCard) {
    return Padding(padding: outer, child: body);
  }
  return Padding(
    padding: outer,
    child: EnjoyCard(child: body),
  );
}

class _LoadingInner extends StatelessWidget {
  const _LoadingInner({required this.t});

  final EnjoyThemeTokens t;

  @override
  Widget build(BuildContext context) {
    const step = kSummaryAvatarSize - kSummaryAvatarOverlap;
    return SkeletonTickerHost(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Skeleton.line(width: 96, height: 12),
                ),
              ),
              SizedBox(width: t.space8),
              SizedBox(
                width: kSummaryAvatarSize + 2 * step,
                height: kSummaryAvatarSize,
                child: Stack(
                  children: List.generate(
                    3,
                    (i) => PositionedDirectional(
                      start: i * step,
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: t.paper, width: 2),
                        ),
                        child: Skeleton.circle(diameter: kSummaryAvatarSize),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Flexible(child: Skeleton.line(width: 72, height: 22)),
              SizedBox(width: t.space16),
              Flexible(child: Skeleton.line(width: 88, height: 22)),
            ],
          ),
          const SizedBox(height: 14),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Skeleton.line(width: 112, height: 12),
          ),
        ],
      ),
    );
  }
}

class _ErrorInner extends StatelessWidget {
  const _ErrorInner({required this.t, required this.cs, required this.onRetry});

  final EnjoyThemeTokens t;
  final ColorScheme cs;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Icon(EnjoyIcons.error, color: cs.error, size: 20),
        SizedBox(width: t.space8),
        Expanded(
          child: Text(
            l10n.errorNetwork,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        EnjoyButton.ghost(
          size: EnjoyButtonSize.small,
          onPressed: onRetry,
          child: Text(l10n.retry),
        ),
      ],
    );
  }
}
