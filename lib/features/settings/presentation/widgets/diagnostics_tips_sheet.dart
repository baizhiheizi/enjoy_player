/// Adaptive sheet housing diagnostics logging, diagnostic export, and tip reset.
library;

import 'dart:async';

import 'package:enjoy_player/core/diagnostics/diagnostic_export_flow.dart';
import 'package:enjoy_player/core/diagnostics/diagnostics_verbose_provider.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/package_info_provider.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/features/onboarding/application/onboarding_progress_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showDiagnosticsTipsSheet(BuildContext context, WidgetRef ref) {
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    builder: (_) => const _DiagnosticsTipsSheetBody(),
  );
}

class _DiagnosticsTipsSheetBody extends ConsumerWidget {
  const _DiagnosticsTipsSheetBody();

  Future<void> _confirmResetProductTips(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.settingsResetProductTipsConfirmTitle,
      message: l10n.settingsResetProductTipsConfirmBody,
      confirmLabel: l10n.settingsResetProductTipsConfirmAction,
      destructive: true,
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(onboardingProgressProvider.notifier).resetAll();
    if (!context.mounted) return;
    AppNotice.success(context, l10n.settingsResetProductTipsDone);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final mq = MediaQuery.of(context);
    final compact = mq.size.width < t.breakpointCompact;
    final bottomInset = compact ? mq.padding.bottom : 0.0;
    final diagnosticsAsync = ref.watch(diagnosticsVerboseProvider);
    final diagnosticsEnabled = diagnosticsAsync.value;

    void setDiagnostics(bool value) => unawaited(
      ref.read(diagnosticsVerboseProvider.notifier).setEnabled(value),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: compact ? double.infinity : t.modalMaxWidth,
        maxHeight: mq.size.height * (compact ? 0.78 : 0.8),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: t.space16 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact)
              SheetHeader(
                title: l10n.settingsDiagnosticsTipsTitle,
                subtitle: l10n.settingsDiagnosticsTipsSubtitle,
              )
            else
              Padding(
                padding: EdgeInsets.fromLTRB(
                  t.space24,
                  t.space20,
                  t.space16,
                  t.space12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.settingsDiagnosticsTipsTitle,
                            style: enjoyDisplayStyle(
                              context,
                              size: 22,
                              color: t.ink,
                            ),
                          ),
                          SizedBox(height: t.space4),
                          Text(
                            l10n.settingsDiagnosticsTipsSubtitle,
                            style: tt.bodySmall?.copyWith(color: t.ink2),
                          ),
                        ],
                      ),
                    ),
                    EnjoyIconButton(
                      icon: EnjoyIcons.close,
                      variant: EnjoyButtonVariant.ghost,
                      size: 36,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonLabel,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsRow(
                  leadingIcon: EnjoyIcons.bug,
                  title: l10n.settingsDiagnosticsLoggingTitle,
                  subtitle: l10n.settingsDiagnosticsLoggingSubtitle,
                  enabled: true,
                  showChevron: false,
                  responsive: false,
                  onTap: diagnosticsEnabled == null
                      ? null
                      : () => setDiagnostics(!diagnosticsEnabled),
                  trailing: diagnosticsAsync.when(
                    data: (enabled) =>
                        EnjoySwitch(value: enabled, onChanged: setDiagnostics),
                    loading: () => const LoadingIcon(size: 20),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
                ),
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    kSettingsRowHorizontalPadding +
                        kSettingsRowLeadingSize +
                        kSettingsRowLeadingGap,
                    0,
                    kSettingsRowHorizontalPadding,
                    t.space12,
                  ),
                  child: Text(
                    l10n.settingsDiagnosticsPrivacyNote,
                    style: tt.labelSmall?.copyWith(color: t.ink3, height: 1.35),
                  ),
                ),
                const SettingsRowDivider(),
                SettingsRow(
                  leadingIcon: EnjoyIcons.archive,
                  title: l10n.settingsDiagnosticsExportTitle,
                  subtitle: l10n.settingsDiagnosticsExportSubtitle,
                  onTap: () => exportDiagnosticReport(
                    context,
                    packageInfoLoader: loadPackageInfo,
                  ),
                  responsive: false,
                ),
                const SettingsRowDivider(),
                SettingsRow(
                  leadingIcon: EnjoyIcons.lightbulb,
                  title: l10n.settingsResetProductTipsTitle,
                  subtitle: l10n.settingsResetProductTipsSubtitle,
                  onTap: () =>
                      unawaited(_confirmResetProductTips(context, ref)),
                  responsive: false,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
