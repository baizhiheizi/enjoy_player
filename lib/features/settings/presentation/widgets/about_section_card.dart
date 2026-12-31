/// About card — app identity, version, update check, diagnostics, and links.
library;

import 'dart:async';

import 'package:enjoy_player/core/diagnostics/diagnostic_export_flow.dart';
import 'package:enjoy_player/core/diagnostics/diagnostics_verbose_provider.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/package_info_provider.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/release/distribution_channel.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/domain/app_links.dart';
import 'package:enjoy_player/features/onboarding/application/onboarding_progress_provider.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/analytics_capture_toggle_row.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/developer_contact_sheet.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/update/presentation/update_notification_dot.dart';
import 'package:enjoy_player/features/update/presentation/update_prompt_host.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutSectionCard extends ConsumerStatefulWidget {
  const AboutSectionCard({super.key});

  @override
  ConsumerState<AboutSectionCard> createState() => _AboutSectionCardState();
}

class _AboutSectionCardState extends ConsumerState<AboutSectionCard> {
  bool _checkingUpdate = false;

  Future<void> _openGitHub(BuildContext context) async {
    final uri = Uri.parse(kEnjoyPlayerGitHubUrl);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      AppNotice.error(
        context,
        AppLocalizations.of(context)!.errorGenericLoadFailed,
      );
    }
  }

  Future<void> _checkUpdates() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      await runManualUpdateCheck(context, ref);
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _confirmResetProductTips() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.settingsResetProductTipsConfirmTitle,
      message: l10n.settingsResetProductTipsConfirmBody,
      confirmLabel: l10n.settingsResetProductTipsConfirmAction,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    await ref.read(onboardingProgressProvider.notifier).resetAll();
    if (!mounted) return;
    AppNotice.success(context, l10n.settingsResetProductTipsDone);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final appVersion = ref.watch(
      packageInfoProvider.select((p) => p.value?.version),
    );
    final diagnosticsAsync = ref.watch(diagnosticsVerboseProvider);
    final diagnosticsEnabled = diagnosticsAsync.value;

    void setDiagnostics(bool value) => unawaited(
      ref.read(diagnosticsVerboseProvider.notifier).setEnabled(value),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EnjoyCard(
          padding: EdgeInsets.all(t.space20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EnjoyLogo(size: 52),
              SizedBox(width: t.space16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            l10n.appTitle,
                            style: enjoyDisplayStyle(
                              context,
                              size: 22,
                              color: t.ink,
                            ),
                          ),
                        ),
                        SizedBox(width: t.space8),
                        if (appVersion != null && appVersion.isNotEmpty)
                          _AboutVersionPill(
                            label: l10n.settingsAboutVersion(appVersion),
                          ),
                      ],
                    ),
                    SizedBox(height: t.space8),
                    Text(
                      l10n.settingsAboutSubtitle,
                      style: tt.bodySmall?.copyWith(
                        color: t.ink2,
                        height: 1.45,
                      ),
                    ),
                    SizedBox(height: t.space12),
                    Text(
                      l10n.settingsAboutMadeWithCare,
                      style: tt.labelMedium?.copyWith(
                        color: t.ink3,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: t.space16),
        EnjoyCard(
          padding: EdgeInsets.zero,
          clip: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isDirectDistributionChannel) ...[
                SettingsRow(
                  leadingIcon: EnjoyIcons.update,
                  title: l10n.settingsCheckForUpdatesTitle,
                  subtitle: l10n.settingsCheckForUpdatesSubtitle,
                  enabled: true,
                  showChevron: !_checkingUpdate,
                  valueBadge:
                      !_checkingUpdate &&
                          ref.watch(updateAvailableBadgeProvider)
                      ? UpdateNotificationDot(
                          ringColor: t.paper,
                          semanticsLabel: l10n.updateAvailableBadgeSemantics,
                        )
                      : null,
                  trailing: _checkingUpdate
                      ? LoadingIcon(size: 18, color: t.brandInk)
                      : null,
                  onTap: _checkingUpdate
                      ? null
                      : () => unawaited(_checkUpdates()),
                  responsive: false,
                ),
                const SettingsRowDivider(),
              ],
              SettingsRow(
                leadingIcon: EnjoyIcons.lightbulb,
                title: l10n.settingsResetProductTipsTitle,
                subtitle: l10n.settingsResetProductTipsSubtitle,
                onTap: () => unawaited(_confirmResetProductTips()),
                responsive: false,
              ),
              const SettingsRowDivider(),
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
                      data: (enabled) => EnjoySwitch(
                        value: enabled,
                        onChanged: setDiagnostics,
                      ),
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
                      style: tt.labelSmall?.copyWith(
                        color: t.ink3,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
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
                leadingIcon: EnjoyIcons.code,
                title: l10n.settingsAboutOpenSourceTitle,
                subtitle: l10n.settingsAboutOpenSourceSubtitle,
                showChevron: false,
                trailing: Icon(
                  EnjoyIcons.openExternal,
                  size: 18,
                  color: t.ink3,
                ),
                onTap: () => _openGitHub(context),
                responsive: false,
              ),
              const SettingsRowDivider(),
              SettingsRow(
                leadingIcon: EnjoyIcons.forum,
                title: l10n.settingsAboutContactTitle,
                subtitle: l10n.settingsAboutContactSubtitle,
                onTap: () => showDeveloperContactSheet(context),
                responsive: false,
              ),
              const SettingsRowDivider(),
              const AnalyticsCaptureToggleRow(),
            ],
          ),
        ),
      ],
    );
  }
}

class _AboutVersionPill extends StatelessWidget {
  const _AboutVersionPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusFull),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space4,
        ),
        child: Text(
          label,
          style: enjoyMonoStyle(
            context,
            size: 12,
            weight: FontWeight.w600,
            color: t.ink2,
          ),
        ),
      ),
    );
  }
}
