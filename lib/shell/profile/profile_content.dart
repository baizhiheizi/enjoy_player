/// Shared, chrome-free body for the signed-in Enjoy profile (Me Hub).
library;

import 'dart:async';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/root_shell_bottom_inset.dart';
import 'package:enjoy_player/core/release/distribution_channel.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/subscription_tier_label.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/application/todays_credits_provider.dart';
import 'package:enjoy_player/features/library/application/learning_statistics_provider.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/daily_goal_sheet.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_entry_cards.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/daily_credits_limit_provider.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/update/presentation/update_notification_dot.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/shell/profile/profile_hero_card.dart';
import 'package:enjoy_player/shell/profile/profile_practice_stats_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const double _kCompactPaneWidth = 600;
const double _kNavValueMaxWidth = 132;

/// The profile view body: optional mobile header with settings gear, hero card,
/// practice/credits summary cards, and two grouped asset/billing nav sections.
class ProfileContent extends ConsumerWidget {
  const ProfileContent({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(profilePracticeStatsProvider);
    ref.invalidate(learningStatisticsProvider);
    ref.invalidate(todaysCreditsUsedProvider);
    await ref.read(authCtrlProvider.notifier).refreshProfile();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final auth = ref.watch(authCtrlProvider);

    return auth.when(
      data: (state) {
        if (state is! AuthSignedIn) {
          return const Center(
            child: AuthRequiredCallout(surface: AuthRequiredSurface.profile),
          );
        }
        final p = state.profile;

        return LayoutBuilder(
          builder: (context, constraints) {
            final metrics = EnjoyPageMetrics.of(
              context,
              kind: EnjoyPageKind.hub,
              paneWidth: constraints.maxWidth,
            );
            final compact = constraints.maxWidth < _kCompactPaneWidth;
            final showMobileSettingsHeader =
                constraints.maxWidth < t.breakpointRail;

            final children = <Widget>[
              if (showMobileSettingsHeader) ...[
                _ProfileMobileHeader(title: l10n.profileTitle),
                const SizedBox(height: 12),
              ],
              ProfileHeroCard(profile: p),
              const SizedBox(height: 20),
              const _ProfileTopCards(
                practice: _ProfilePracticeCardSlot(),
                credits: _ProfileCreditsCardSlot(),
              ),
              const SizedBox(height: 20),
              _ProfileGroupedNav(
                heading: l10n.profileGroupLearningAssets,
                rows: const [SpeechDnaProfileEntryRow(), _ProfileVocabNavRow()],
              ),
              const SizedBox(height: 20),
              _ProfileGroupedNav(
                heading: l10n.profileGroupMembershipBilling,
                rows: [
                  const _ProfileSubscriptionNavRow(),
                  SettingsRow(
                    leadingIcon: EnjoyIcons.receipt,
                    title: l10n.profileCreditsUsageTile,
                    subtitle: l10n.profileCreditsUsageSubtitle,
                    onTap: () => context.push(kCreditsRoutePath),
                    responsive: false,
                  ),
                ],
              ),
            ];

            return EnjoyRefreshIndicator(
              onRefresh: () => _refresh(ref),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: metrics.padding(
                  top: compact ? 12 : 44,
                  bottom: rootShellBottomNavClearance(context) + t.space24,
                ),
                children: children,
              ),
            );
          },
        );
      },
      loading: () => const SkeletonProfile(),
      error: (e, _) => Center(
        child: ErrorState(
          message: l10n.errorGenericLoadFailed,
          onRetry: () => unawaited(_refresh(ref)),
        ),
      ),
    );
  }
}

class _ProfileMobileHeader extends StatelessWidget {
  const _ProfileMobileHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: enjoyDisplayStyle(
                context,
                size: 24,
                color: t.ink,
                letterSpacing: -0.4,
              ),
            ),
          ),
        ),
        const _ProfileHeaderSettingsButton(),
      ],
    );
  }
}

class _ProfileHeaderSettingsButton extends ConsumerWidget {
  const _ProfileHeaderSettingsButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final hasUpdate =
        isDirectDistributionChannel && ref.watch(updateAvailableBadgeProvider);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        EnjoyIconButton(
          key: const ValueKey<String>('profile-settings-gear-button'),
          icon: EnjoyIcons.settings,
          variant: EnjoyButtonVariant.secondary,
          size: 40,
          tooltip: l10n.settingsTitle,
          onPressed: () => context.push(AppRoutes.settings),
        ),
        if (hasUpdate)
          PositionedDirectional(
            top: 6,
            end: 6,
            child: IgnorePointer(
              child: UpdateNotificationDot(
                key: const ValueKey<String>('profile-settings-update-dot'),
                ringColor: t.paper,
                semanticsLabel: l10n.updateAvailableBadgeSemantics,
              ),
            ),
          ),
      ],
    );
  }
}

class _ProfileTopCards extends StatelessWidget {
  const _ProfileTopCards({required this.practice, required this.credits});

  final Widget practice;
  final Widget credits;

  static const double _kSplitMinWidth = 720;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _kSplitMinWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [practice, const SizedBox(height: 20), credits],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 13, child: practice),
              const SizedBox(width: 20),
              Expanded(flex: 10, child: credits),
            ],
          ),
        );
      },
    );
  }
}

class _ProfileGroupedNav extends StatelessWidget {
  const _ProfileGroupedNav({required this.heading, required this.rows});

  final String heading;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) children.add(const SettingsRowDivider());
      children.add(rows[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(
            start: t.space4,
            bottom: t.space8,
          ),
          child: EnjoyOverline(heading),
        ),
        EnjoyCard(
          padding: EdgeInsets.zero,
          clip: true,
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ],
    );
  }
}

class _ProfilePracticeCardSlot extends ConsumerWidget {
  const _ProfilePracticeCardSlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(
      authCtrlProvider.select((a) {
        final state = a.value;
        return state is AuthSignedIn ? state.profile.goal : null;
      }),
    );
    return ProfilePracticeCard(
      stats: ref.watch(profilePracticeStatsProvider).value,
      goalMinutes: goal,
      onEditGoal: () =>
          unawaited(showDailyGoalSheet(context, ref, currentGoal: goal)),
    );
  }
}

class _ProfileCreditsCardSlot extends ConsumerWidget {
  const _ProfileCreditsCardSlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tier = ref.watch(currentTierProvider);
    final dailyLimit = ref.watch(dailyCreditsLimitProvider);
    final creditsUsed = ref.watch(todaysCreditsUsedProvider).value;
    final permanent = ref
        .watch(creditsSummaryProvider)
        .value
        ?.permanentAvailable;
    return ProfileCreditsCard(
      used: creditsUsed,
      limit: dailyLimit,
      permanent: permanent,
      tier: tier,
    );
  }
}

class _ProfileVocabNavRow extends ConsumerWidget {
  const _ProfileVocabNavRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final dueCount = ref.watch(vocabularyStatsProvider.select((s) => s.due));
    return SettingsRow(
      leadingIcon: EnjoyIcons.book,
      leadingIconTone: EnjoyIconTileTone.brand,
      title: l10n.vocabularyProfileEntry,
      subtitle: l10n.vocabularyProfileEntryHint,
      valueBadge: dueCount > 0
          ? SettingsValuePill(
              label: l10n.vocabularyReviewDueValue(dueCount),
              foregroundColor: t.brandInk,
              mono: true,
              fontWeight: FontWeight.w500,
              maxWidth: _kNavValueMaxWidth,
            )
          : null,
      onTap: () => context.push(AppRoutes.vocabulary),
      responsive: false,
    );
  }
}

class _ProfileSubscriptionNavRow extends ConsumerWidget {
  const _ProfileSubscriptionNavRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tier = ref.watch(currentTierProvider);
    return SettingsRow(
      leadingIcon: EnjoyIcons.crown,
      leadingIconTone: EnjoyIconTileTone.brand,
      title: l10n.profileSubscriptionTile,
      subtitle: l10n.profileSubscriptionSubtitle,
      valueBadge: SettingsValuePill(
        label: subscriptionTierLabel(l10n, tier),
        foregroundColor: t.ink3,
        maxWidth: _kNavValueMaxWidth,
      ),
      onTap: () => context.push(kSubscriptionRoutePath),
      responsive: false,
    );
  }
}
