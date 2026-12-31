/// Presentation-layer section specs for the Settings hub.
library;

import 'package:enjoy_player/core/release/distribution_channel.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/settings/domain/settings_search_entry.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/about_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/account_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/appearance_device_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/developer_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/learning_language_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/sync_services_section.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One searchable row of a section.
class SettingsRowSpec {
  const SettingsRowSpec({
    required this.rowId,
    required this.title,
    this.searchableText,
    this.isVisible = _alwaysVisible,
  });

  final String rowId;
  final String Function(AppLocalizations l10n) title;
  final List<String> Function(AppLocalizations l10n)? searchableText;
  final bool Function() isVisible;
}

/// Presentation shape of one top-level Settings section.
class SettingsSectionSpec {
  const SettingsSectionSpec({
    required this.sectionId,
    required this.icon,
    required this.title,
    required this.hint,
    this.searchableText,
    this.rows = const [],
    this.isVisible = _alwaysVisible,
    required this.body,
    this.wrapInCard = true,
    this.collapsedByDefault = false,
  });

  final String sectionId;
  final IconData icon;
  final String Function(AppLocalizations l10n) title;
  final String Function(AppLocalizations l10n) hint;
  final List<String> Function(AppLocalizations l10n)? searchableText;
  final List<SettingsRowSpec> rows;
  final bool Function() isVisible;
  final Widget Function() body;
  final bool wrapInCard;
  final bool collapsedByDefault;

  List<String> resolveSearchableText(AppLocalizations l10n) =>
      searchableText?.call(l10n) ?? <String>[hint(l10n)];
}

bool _alwaysVisible() => true;

/// Every top-level Settings section spec; ordering derives from
/// `kSettingsRegistry`.
final List<SettingsSectionSpec> kSettingsSectionSpecs = [
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.learningLanguage,
    icon: EnjoyIcons.language,
    title: (l10n) => l10n.settingsSectionLearningLanguage,
    hint: (l10n) => l10n.settingsSectionLearningLanguageHint,
    rows: [
      SettingsRowSpec(
        rowId: 'dailyGoal',
        title: (l10n) => l10n.profileSectionGoal,
        searchableText: (l10n) => const [
          'goal',
          'daily',
          'minutes',
          '目标',
          '分钟',
          '每日',
        ],
      ),
      SettingsRowSpec(
        rowId: 'learningLanguage',
        title: (l10n) => l10n.settingsAppearanceLearningLanguage,
      ),
      SettingsRowSpec(
        rowId: 'nativeLanguage',
        title: (l10n) => l10n.settingsAppearanceNativeLanguage,
      ),
      SettingsRowSpec(
        rowId: 'displayLanguage',
        title: (l10n) => l10n.settingsAppearanceDisplayLanguage,
      ),
    ],
    body: () => const LearningLanguageSectionBody(),
    collapsedByDefault: true,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.appearanceDevice,
    icon: EnjoyIcons.palette,
    title: (l10n) => l10n.settingsSectionAppearanceDevice,
    hint: (l10n) => isDesktop
        ? l10n.settingsSectionAppearanceDeviceHintDesktop
        : l10n.settingsSectionAppearanceDeviceHintMobile,
    rows: [
      SettingsRowSpec(
        rowId: 'theme',
        title: (l10n) => l10n.settingsAppearanceTheme,
        searchableText: (l10n) => [
          l10n.settingsAppearanceThemeSystem,
          l10n.settingsAppearanceThemeLight,
          l10n.settingsAppearanceThemeDark,
          'dark',
          'light',
          'theme',
          '深色',
          '浅色',
          '暗色',
          '主题',
        ],
      ),
      SettingsRowSpec(
        rowId: 'micPicker',
        title: (l10n) => l10n.settingsRecordingMicTitle,
        searchableText: (l10n) => const ['mic', 'microphone', '麦克风', '录音'],
      ),
      SettingsRowSpec(
        rowId: 'openCheatsheet',
        title: (l10n) => l10n.settingsKeyboardOpenCheatsheet,
        isVisible: () => isDesktop,
        searchableText: (l10n) => [
          l10n.hotkeysSectionKeyboard,
          'keyboard shortcuts',
          'shortcuts',
          'hotkeys',
          '快捷键',
        ],
      ),
      SettingsRowSpec(
        rowId: 'customize',
        title: (l10n) => l10n.settingsKeyboardCustomizeTitle,
        isVisible: () => isDesktop,
        searchableText: (l10n) => [
          l10n.hotkeysSectionKeyboard,
          'keyboard shortcuts',
          'shortcuts',
          'hotkeys',
          '快捷键',
        ],
      ),
    ],
    body: () => const AppearanceDeviceSectionBody(),
    collapsedByDefault: true,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.syncServices,
    icon: EnjoyIcons.cloudSync,
    title: (l10n) => l10n.settingsSectionSyncServices,
    hint: (l10n) => l10n.settingsSectionSyncServicesHint,
    searchableText: (l10n) => [
      l10n.settingsSectionSyncServicesHint,
      l10n.settingsSectionSync,
      l10n.settingsSectionAi,
      l10n.settingsSectionNetwork,
      'proxy',
      'vpn',
      '代理',
      '同步',
    ],
    rows: [
      SettingsRowSpec(
        rowId: 'syncStatus',
        title: (l10n) => l10n.syncSettingsTileTitle,
      ),
      SettingsRowSpec(
        rowId: 'aiProviders',
        title: (l10n) => l10n.settingsAiProvidersTileTitle,
      ),
      SettingsRowSpec(
        rowId: 'proxyMode',
        title: (l10n) => l10n.settingsNetworkProxyModeTitle,
        searchableText: (l10n) => const ['proxy', 'vpn', 'clash', '代理'],
      ),
      SettingsRowSpec(
        rowId: 'testConnection',
        title: (l10n) => l10n.settingsNetworkTestButton,
      ),
    ],
    body: () => const SyncServicesSectionBody(),
    collapsedByDefault: true,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.accountSecurity,
    icon: EnjoyIcons.shield,
    title: (l10n) => l10n.settingsSectionAccountSecurity,
    hint: (l10n) => l10n.settingsSectionAccountSecurityHint,
    rows: [
      SettingsRowSpec(
        rowId: 'editProfile',
        title: (l10n) => l10n.profileEditEntry,
        searchableText: (l10n) => const [
          'profile',
          'name',
          'avatar',
          '资料',
          '头像',
        ],
      ),
      SettingsRowSpec(
        rowId: 'signOut',
        title: (l10n) => l10n.authSignOut,
        searchableText: (l10n) => const [
          'sign out',
          'logout',
          'log out',
          '退出登录',
          '登出',
        ],
      ),
      SettingsRowSpec(
        rowId: 'deleteAccount',
        title: (l10n) => l10n.authDeleteAccount,
        searchableText: (l10n) => const [
          'delete',
          'remove',
          'account',
          '删除',
          '注销',
          '删除账号',
        ],
      ),
    ],
    body: () => const AccountSection(),
    wrapInCard: false,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.privacyAbout,
    icon: EnjoyIcons.info,
    title: (l10n) => l10n.settingsSectionPrivacyAbout,
    hint: (l10n) => l10n.settingsSectionPrivacyAboutHint,
    rows: [
      SettingsRowSpec(
        rowId: 'analyticsCapture',
        title: (l10n) => l10n.settingsAnalyticsCaptureTitle,
        searchableText: (l10n) => const [
          'analytics',
          '分析',
          'usage',
          '使用',
          'privacy',
          '隐私',
          'telemetry',
          '遥测',
          'posthog',
          '数据',
        ],
      ),
      SettingsRowSpec(
        rowId: 'diagnosticsTips',
        title: (l10n) => l10n.settingsDiagnosticsTipsTitle,
        searchableText: (l10n) => const [
          'log',
          'logs',
          'debug',
          'diagnostics',
          'export',
          'zip',
          'report',
          'tips',
          'onboarding',
          'guide',
          '日志',
          '诊断',
          '导出',
          '提示',
          '引导',
        ],
      ),
      SettingsRowSpec(
        rowId: 'diagnosticLogging',
        title: (l10n) => l10n.settingsDiagnosticsLoggingTitle,
        searchableText: (l10n) => const [
          'log',
          'logs',
          'debug',
          'diagnostics',
          '日志',
          '诊断',
        ],
      ),
      SettingsRowSpec(
        rowId: 'exportDiagnostics',
        title: (l10n) => l10n.settingsDiagnosticsExportTitle,
        searchableText: (l10n) => const [
          'export',
          'log',
          'logs',
          'zip',
          'report',
          '导出',
          '日志',
          '诊断',
        ],
      ),
      SettingsRowSpec(
        rowId: 'resetProductTips',
        title: (l10n) => l10n.settingsResetProductTipsTitle,
        searchableText: (l10n) => const [
          'tips',
          'onboarding',
          'guide',
          '提示',
          '引导',
        ],
      ),
      SettingsRowSpec(
        rowId: 'checkForUpdates',
        title: (l10n) => l10n.settingsCheckForUpdatesTitle,
        isVisible: () => isDirectDistributionChannel,
        searchableText: (l10n) => const [
          'update',
          'version',
          'upgrade',
          '更新',
          '版本',
          '检查更新',
        ],
      ),
      SettingsRowSpec(
        rowId: 'openSource',
        title: (l10n) => l10n.settingsAboutOpenSourceTitle,
        searchableText: (l10n) => const ['github', 'license', 'source', '开源'],
      ),
      SettingsRowSpec(
        rowId: 'contact',
        title: (l10n) => l10n.settingsAboutContactTitle,
        searchableText: (l10n) => const [
          'email',
          '邮件',
          'wechat',
          '微信',
          'mixin',
          'feedback',
          '反馈',
          'bug report',
          'bug',
        ],
      ),
    ],
    body: () => const AboutSectionBody(),
    wrapInCard: false,
    collapsedByDefault: true,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.developer,
    icon: EnjoyIcons.developer,
    title: (l10n) => l10n.settingsSectionDeveloper,
    hint: (l10n) => l10n.settingsSectionDeveloperHint,
    isVisible: () => !kReleaseMode,
    rows: [
      SettingsRowSpec(
        rowId: 'apiBaseUrl',
        title: (l10n) => l10n.settingsApiBaseUrl,
      ),
      SettingsRowSpec(
        rowId: 'aiApiBaseUrl',
        title: (l10n) => l10n.settingsAiApiBaseUrl,
      ),
      SettingsRowSpec(
        rowId: 'aiPlayground',
        title: (l10n) => l10n.settingsAiPlaygroundTileTitle,
      ),
    ],
    body: () => const DeveloperSectionBody(),
    collapsedByDefault: true,
  ),
];

final Map<String, SettingsSectionSpec> _specsById = {
  for (final spec in kSettingsSectionSpecs) spec.sectionId: spec,
};

SettingsSectionSpec? settingsSectionSpecById(String sectionId) =>
    _specsById[sectionId];

List<SettingsSearchEntry> localizedSettingsRegistry(AppLocalizations l10n) {
  final entries = <SettingsSearchEntry>[];
  for (final d in kSettingsRegistry) {
    final spec = _specsById[d.sectionId];
    if (spec == null || !spec.isVisible()) continue;
    if (d.isSectionHeader) {
      entries.add(
        SettingsSearchEntry(
          descriptor: d,
          title: spec.title(l10n),
          keywords: spec.resolveSearchableText(l10n),
        ),
      );
      continue;
    }
    var title = '';
    var searchableText = const <String>[];
    var rowVisible = true;
    for (final row in spec.rows) {
      if (row.rowId == d.rowId) {
        rowVisible = row.isVisible();
        title = row.title(l10n);
        searchableText = row.searchableText?.call(l10n) ?? const <String>[];
        break;
      }
    }
    if (!rowVisible) continue;
    entries.add(
      SettingsSearchEntry(
        descriptor: d,
        title: title,
        keywords: searchableText,
      ),
    );
  }
  return entries;
}

List<SettingsSectionSpec> visibleSettingsSections(
  AppLocalizations l10n,
  String query,
) {
  final searching = query.trim().isNotEmpty;
  final matchedSectionIds = searching
      ? filterSettingsEntries(
          query,
          localizedSettingsRegistry(l10n),
        ).map((e) => e.sectionId).toSet()
      : const <String>{};

  final result = <SettingsSectionSpec>[];
  for (final d in kSettingsRegistry) {
    if (!d.isSectionHeader) continue;
    final spec = _specsById[d.sectionId];
    if (spec == null || !spec.isVisible()) continue;
    if (searching && !matchedSectionIds.contains(spec.sectionId)) continue;
    result.add(spec);
  }
  return result;
}
