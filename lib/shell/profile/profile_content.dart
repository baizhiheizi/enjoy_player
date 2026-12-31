/// Shared, chrome-free body for the signed-in Enjoy profile.
///
/// Used exclusively by the Profile tab ([ProfileScreen]). Preferences are
/// now on a separate screen reached via the Preferences entry tile.
library;

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/root_shell_bottom_inset.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/subscription_tier_label.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/delete_account_flow.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/application/todays_credits_provider.dart';
import 'package:enjoy_player/features/library/application/learning_statistics_provider.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_entry_cards.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/daily_credits_limit_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/presentation/delete_account_store_notice.dart';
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

/// The profile view body: hero card, practice stats, account nav cards,
/// and separated sign-out / delete account actions.
///
/// Used exclusively by the Profile tab ([ProfileScreen]). The content is a
/// scrollable, pull-to-refreshable list sized to the shell body.
class ProfileContent extends ConsumerStatefulWidget {
  const ProfileContent({super.key});

  @override
  ConsumerState<ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends ConsumerState<ProfileContent> {
  bool _signingOut = false;
  bool _deletingAccount = false;

  bool get _accountActionBusy => _signingOut || _deletingAccount;

  Future<void> _refresh() async {
    ref.invalidate(profilePracticeStatsProvider);
    ref.invalidate(learningStatisticsProvider);
    ref.invalidate(todaysCreditsUsedProvider);
    await ref.read(authCtrlProvider.notifier).refreshProfile();
  }

  Future<void> _confirmAndSignOut() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.profileSignOutConfirmTitle,
      message: l10n.profileSignOutConfirmMessage,
      confirmLabel: l10n.authSignOut,
      useRootNavigator: true,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _signingOut = true);
    try {
      await ref.read(authCtrlProvider.notifier).signOut();
      if (!mounted) return;
      context.go(AppRoutes.signIn);
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _confirmAndDeleteAccount() async {
    final storeNotice = resolveDeleteAccountStoreNotice(
      ref.read(subscriptionStatusViewProvider).value,
    );
    await confirmAndDeleteAccount(
      context,
      ref,
      storeNotice: storeNotice,
      onDeletingChanged: (deleting) {
        if (mounted) setState(() => _deletingAccount = deleting);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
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

        final learning = p.learningLanguage;
        final prefsValue = [
          if (p.goal != null) '${p.goal} ${l10n.profileMinutesUnit}',
          if (learning != null && learning.isNotEmpty)
            focusLanguageLabel(l10n, learning),
        ].join(' · ');

        final children = <Widget>[
          ProfileHeroCard(profile: p),
          const SizedBox(height: 20),
          const _ProfileTopCards(
            practice: _ProfilePracticeCardSlot(),
            credits: _ProfileCreditsCardSlot(),
          ),
          const SizedBox(height: 20),
          const _ProfileNavSection(
            rows: [SpeechDnaProfileEntryRow(), _ProfileVocabNavRow()],
          ),
          const SizedBox(height: 20),
          _ProfileNavSection(
            rows: [
              const _ProfileSubscriptionNavRow(),
              SettingsRow(
                leadingIcon: EnjoyIcons.receipt,
                title: l10n.profileCreditsUsageTile,
                subtitle: l10n.profileCreditsUsageSubtitle,
                onTap: () => context.push(kCreditsRoutePath),
                responsive: false,
              ),
              SettingsRow(
                leadingIcon: EnjoyIcons.tune,
                title: l10n.profileSectionPreferences,
                subtitle: l10n.profileSectionPreferencesHint,
                valueBadge: prefsValue.isEmpty
                    ? null
                    : SettingsValuePill(
                        label: prefsValue,
                        maxWidth: _kNavValueMaxWidth,
                      ),
                onTap: () => context.push(AppRoutes.profilePreferences),
              ),
              const _ProfileSettingsNavRow(),
            ],
          ),
          SizedBox(height: t.space24),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: EnjoyButton.secondary(
              onPressed: _accountActionBusy ? null : _confirmAndSignOut,
              child: Text(l10n.authSignOut),
            ),
          ),
          SizedBox(height: t.space20),
          Divider(height: 1, thickness: 1, color: t.line),
          SizedBox(height: t.space12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: DeleteAccountButton(
              busy: _deletingAccount,
              onPressed: _accountActionBusy ? null : _confirmAndDeleteAccount,
            ),
          ),
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            final metrics = EnjoyPageMetrics.of(
              context,
              kind: EnjoyPageKind.hub,
              paneWidth: constraints.maxWidth,
            );
            final compact = constraints.maxWidth < _kCompactPaneWidth;
            return EnjoyRefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: metrics.padding(
                  top: compact ? 16 : 44,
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
          onRetry: _refresh,
        ),
      ),
    );
  }
}

/// Practice and Credits today side by side; stacked on narrow panes.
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

/// Zero-padding [EnjoyCard] of [SettingsRow]s separated by [SettingsRowDivider].
class _ProfileNavSection extends StatelessWidget {
  const _ProfileNavSection({required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) children.add(const SettingsRowDivider());
      children.add(rows[i]);
    }
    return EnjoyCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _ProfilePracticeCardSlot extends ConsumerWidget {
  const _ProfilePracticeCardSlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ProfilePracticeCard(
      stats: ref.watch(profilePracticeStatsProvider).value,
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
    final dueCount = ref.watch(vocabularyStatsProvider.select((s) => s.due));
    return SettingsRow(
      leadingIcon: EnjoyIcons.book,
      leadingIconTone: EnjoyIconTileTone.brand,
      title: l10n.vocabularyProfileEntry,
      subtitle: l10n.vocabularyProfileEntryHint,
      valueBadge: dueCount > 0
          ? SettingsValuePill(
              label: l10n.vocabularyReviewDueValue(dueCount),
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
    final tier = ref.watch(currentTierProvider);
    return SettingsRow(
      leadingIcon: EnjoyIcons.crown,
      leadingIconTone: EnjoyIconTileTone.brand,
      title: l10n.profileSubscriptionTile,
      subtitle: l10n.profileSubscriptionSubtitle,
      valueBadge: SettingsValuePill(
        label: subscriptionTierLabel(l10n, tier),
        maxWidth: _kNavValueMaxWidth,
      ),
      onTap: () => context.push(kSubscriptionRoutePath),
      responsive: false,
    );
  }
}

class _ProfileSettingsNavRow extends ConsumerWidget {
  const _ProfileSettingsNavRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final hasUpdate = ref.watch(updateAvailableBadgeProvider);
    return SettingsRow(
      leadingIcon: EnjoyIcons.settings,
      title: l10n.settingsTitle,
      subtitle: l10n.profileSettingsHint,
      valueBadge: hasUpdate
          ? UpdateNotificationDot(
              semanticsLabel: l10n.updateAvailableBadgeSemantics,
            )
          : null,
      onTap: () => context.push(AppRoutes.settings),
      responsive: false,
    );
  }
}
