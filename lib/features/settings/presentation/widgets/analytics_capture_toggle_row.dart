/// "Usage analytics" opt-out row (ADR-0086).
library;

import 'dart:async';

import 'package:enjoy_player/core/analytics/analytics_capture_pref.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final class AnalyticsCaptureToggleRow extends ConsumerWidget {
  const AnalyticsCaptureToggleRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final prefAsync = ref.watch(analyticsCapturePrefProvider);
    final currentValue = prefAsync.value;

    void setEnabled(bool value) => unawaited(
      ref.read(analyticsCapturePrefProvider.notifier).setEnabled(value),
    );

    return SettingsRow(
      leadingIcon: EnjoyIcons.insights,
      title: l10n.settingsAnalyticsCaptureTitle,
      subtitle: l10n.settingsAnalyticsCaptureSubtitle,
      enabled: true,
      showChevron: false,
      responsive: false,
      onTap: currentValue == null ? null : () => setEnabled(!currentValue),
      trailing: prefAsync.when(
        data: (enabled) => EnjoySwitch(value: enabled, onChanged: setEnabled),
        loading: () => const LoadingIcon(size: 20),
        error: (_, _) => const SizedBox.shrink(),
      ),
    );
  }
}
