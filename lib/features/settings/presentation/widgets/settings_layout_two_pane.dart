/// Two-pane Settings desktop layout (at/above [kSettingsTwoPaneMinWidth]).
library;

import 'package:enjoy_player/core/release/distribution_channel.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/settings/application/settings_search_query_provider.dart';
import 'package:enjoy_player/features/settings/application/settings_selected_section_provider.dart';
import 'package:enjoy_player/features/settings/domain/settings_search_entry.dart';
import 'package:enjoy_player/features/settings/presentation/settings_section_spec.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_no_results.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_section_card.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_section_rail_item.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/update/presentation/update_notification_dot.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double _kRailWidth = 220;

class SettingsLayoutTwoPane extends ConsumerWidget {
  const SettingsLayoutTwoPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final query = ref.watch(settingsSearchQueryProvider);
    final selected = ref.watch(settingsSelectedSectionProvider);
    final hasUpdate =
        isDirectDistributionChannel && ref.watch(updateAvailableBadgeProvider);

    final sections = visibleSettingsSections(l10n, query);
    if (sections.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(top: t.space8),
          child: const SettingsNoResults(),
        ),
      );
    }

    final railSectionIds = [for (final spec in sections) spec.sectionId];
    final effectiveSelected = railSectionIds.contains(selected)
        ? selected
        : railSectionIds.first;
    if (effectiveSelected != selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref
            .read(settingsSelectedSectionProvider.notifier)
            .select(effectiveSelected);
      });
    }
    final spec = sections.firstWhere((s) => s.sectionId == effectiveSelected);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _kRailWidth,
          child: SingleChildScrollView(
            padding: EdgeInsets.only(top: t.space8, bottom: t.space24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final railSpec in sections)
                  SettingsSectionRailItem(
                    icon: railSpec.icon,
                    label: railSpec.title(l10n),
                    selected: railSpec.sectionId == effectiveSelected,
                    trailing:
                        hasUpdate &&
                            railSpec.sectionId ==
                                SettingsSectionIds.privacyAbout
                        ? UpdateNotificationDot(
                            ringColor: railSpec.sectionId == effectiveSelected
                                ? t.paper
                                : t.ground,
                            semanticsLabel: l10n.updateAvailableBadgeSemantics,
                          )
                        : null,
                    onTap: () => ref
                        .read(settingsSelectedSectionProvider.notifier)
                        .select(railSpec.sectionId),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(bottom: t.space32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  spec.title(l10n),
                  style: enjoyDisplayStyle(
                    context,
                    size: 26,
                    color: t.ink,
                    height: 1.2,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 20),
                  child: Text(
                    spec.hint(l10n),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontSize: 13.5, color: t.ink3),
                  ),
                ),
                spec.wrapInCard
                    ? SettingsSectionCard(
                        title: spec.title(l10n),
                        hint: spec.hint(l10n),
                        icon: spec.icon,
                        padding: EdgeInsets.zero,
                        child: spec.body(),
                      )
                    : spec.body(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
