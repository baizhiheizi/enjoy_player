/// Privacy & About card — identity, analytics, diagnostics sheet, updates, links.
library;

import 'dart:async';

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
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/domain/app_links.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/analytics_capture_toggle_row.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/developer_contact_sheet.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/diagnostics_tips_sheet.dart';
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final appVersion = ref.watch(
      packageInfoProvider.select((p) => p.value?.version),
    );
    final diagnosticsEnabled = ref.watch(
      diagnosticsVerboseProvider.select((a) => a.value),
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
                          Text(
                            l10n.settingsAboutVersion(appVersion),
                            style: enjoyMonoStyle(
                              context,
                              size: 12.5,
                              weight: FontWeight.w500,
                              color: t.ink3,
                            ),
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
              const AnalyticsCaptureToggleRow(),
              const SettingsRowDivider(),
              SettingsRow(
                leadingIcon: EnjoyIcons.bug,
                title: l10n.settingsDiagnosticsTipsTitle,
                subtitle: l10n.settingsDiagnosticsTipsSubtitle,
                valueBadge: diagnosticsEnabled == null
                    ? null
                    : SettingsValuePill(
                        label: diagnosticsEnabled
                            ? l10n.settingsDiagnosticsLoggingOn
                            : l10n.settingsDiagnosticsLoggingOff,
                        foregroundColor: diagnosticsEnabled
                            ? t.brandInk
                            : t.ink3,
                      ),
                onTap: () => unawaited(showDiagnosticsTipsSheet(context, ref)),
                responsive: false,
              ),
              if (isDirectDistributionChannel) ...[
                const SettingsRowDivider(),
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
              ],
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
            ],
          ),
        ),
      ],
    );
  }
}
