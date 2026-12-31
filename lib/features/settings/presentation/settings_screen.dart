/// Settings hub — searchable, single-column on mobile, two-pane on desktop.
///
/// See docs/features/settings.md. Section
/// content lives in `widgets/sections/*.dart`; layout composition lives in
/// `widgets/settings_layout_single_column.dart` and
/// `widgets/settings_layout_two_pane.dart`.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_layout_hub.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_layout_two_pane.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_search_field.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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
    final searchField = SettingsSearchField(key: _searchFieldKey);

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final metrics = EnjoyPageMetrics.of(
            context,
            kind: EnjoyPageKind.hub,
            paneWidth: constraints.maxWidth,
          );
          final twoPane = constraints.maxWidth >= t.breakpointRail;
          if (!twoPane) {
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.symmetric(
                    horizontal: metrics.horizontalInset,
                  ),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: _EditorialHeaderSlot(metrics: metrics),
                      ),
                      SliverToBoxAdapter(child: searchField),
                      const SliverToBoxAdapter(child: SettingsLayoutHub()),
                    ],
                  ),
                ),
              ],
            );
          }

          final twoPaneMaxWidth = t.hubMaxWidth + t.sidebarWidth;
          final hPad = math.max(
            metrics.gutter,
            (constraints.maxWidth - twoPaneMaxWidth) / 2,
          );

          return Column(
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
          );
        },
      ),
    );
  }
}

/// Thin slot so [EditorialHeader] resolves [AppLocalizations] without adding
/// a nested [LayoutBuilder]; [metrics] supplies the width while `padding:`
/// controls the horizontal insets in column mode. On desktop two-pane layouts
/// [searchField] rides the header row so the same keyed field survives
/// breakpoint resizes.
class _EditorialHeaderSlot extends ConsumerWidget {
  const _EditorialHeaderSlot({required this.metrics, this.searchField});

  final EnjoyPageMetrics metrics;
  final Widget? searchField;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    return EditorialHeader(
      metrics: metrics,
      title: l10n.settingsTitle,
      widthMode: EditorialHeaderWidthMode.column,
      columnMaxWidth: t.hubMaxWidth,
      padding: EdgeInsets.fromLTRB(0, t.space24, 0, t.space16),
      trailing: searchField == null
          ? null
          : SizedBox(width: _kHeaderSearchWidth, child: searchField),
    );
  }
}

const double _kHeaderSearchWidth = 280;
