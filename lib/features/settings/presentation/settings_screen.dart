/// Settings hub — searchable, single-column on mobile, two-pane on desktop.
library;

import 'dart:math' as math;

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_subpage_app_bar.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_layout_hub.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_layout_two_pane.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_search_field.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Minimum content pane width for the two-pane desktop Settings layout
/// (220px rail + 24px gap + >= 416px detail pane).
const double kSettingsTwoPaneMinWidth = 660;

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final GlobalKey _searchFieldKey = GlobalKey(
    debugLabel: 'settings-search-field',
  );

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final canPop = Navigator.of(context).canPop();

    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics = EnjoyPageMetrics.of(
          context,
          kind: EnjoyPageKind.hub,
          paneWidth: constraints.maxWidth,
        );
        final twoPane = constraints.maxWidth >= kSettingsTwoPaneMinWidth;
        final searchField = SettingsSearchField(
          key: _searchFieldKey,
          padding: twoPane ? EdgeInsets.zero : null,
        );

        if (!twoPane) {
          return Scaffold(
            appBar: canPop
                ? EnjoySubpageAppBar(title: l10n.settingsTitle)
                : null,
            body: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.symmetric(
                    horizontal: metrics.horizontalInset,
                  ),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      if (canPop)
                        SliverToBoxAdapter(child: SizedBox(height: t.space12))
                      else
                        SliverToBoxAdapter(
                          child: _EditorialHeaderSlot(metrics: metrics),
                        ),
                      SliverToBoxAdapter(child: searchField),
                      const SliverToBoxAdapter(child: SettingsLayoutHub()),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        final twoPaneMaxWidth = t.hubMaxWidth + t.sidebarWidth;
        final hPad = math.max(
          metrics.gutter,
          (constraints.maxWidth - twoPaneMaxWidth) / 2,
        );

        return Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 0, hPad, t.space20),
                child: _EditorialHeaderSlot(
                  metrics: metrics,
                  searchField: searchField,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: hPad),
                  child: const SettingsLayoutTwoPane(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EditorialHeaderSlot extends ConsumerWidget {
  const _EditorialHeaderSlot({required this.metrics, this.searchField});

  final EnjoyPageMetrics metrics;
  final Widget? searchField;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final trailingSearch = searchField;
    return EditorialHeader(
      metrics: metrics,
      title: l10n.settingsTitle,
      widthMode: trailingSearch != null
          ? EditorialHeaderWidthMode.gutter
          : EditorialHeaderWidthMode.column,
      columnMaxWidth: trailingSearch != null ? null : t.hubMaxWidth,
      padding: EdgeInsets.fromLTRB(0, t.space24, 0, t.space16),
      trailing: trailingSearch == null
          ? null
          : SizedBox(width: _kHeaderSearchWidth, child: trailingSearch),
    );
  }
}

const double _kHeaderSearchWidth = 280;
