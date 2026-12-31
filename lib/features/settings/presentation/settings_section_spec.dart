/// Presentation-layer section specs for the Settings hub.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/settings/domain/settings_search_entry.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/about_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/account_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/ai_providers_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/appearance_language_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/cloud_sync_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/developer_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/keyboard_shortcuts_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/network_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/recording_section.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One searchable row of a section.
class SettingsRowSpec {
  const SettingsRowSpec({
    required this.rowId,
    required this.title,
    this.searchableText,
  });

  final String rowId;
  final String Function(AppLocalizations l10n) title;
  final List<String> Function(AppLocalizations l10n)? searchableText;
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
    sectionId: SettingsSectionIds.account,
    icon: EnjoyIcons.person,
    title: (l10n) => l10n.settingsSectionAccount,
    hint: (l10n) => l10n.settingsSectionAccountHint,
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
        rowId: 'subscription',
        title: (l10n) => l10n.profileSubscriptionTile,
        searchableText: (l10n) => const ['pro', 'plan', 'billing', '订阅', '会员'],
      ),
      SettingsRowSpec(
        rowId: 'creditsUsage',
        title: (l10n) => l10n.profileCreditsUsageTile,
        searchableText: (l10n) => const [
          'credits',
          'usage',
          'balance',
          '积分',
          '额度',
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
    ],
    body: () => const AccountSection(),
    wrapInCard: false,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.cloudSync,
    icon: EnjoyIcons.cloudSync,
    title: (l10n) => l10n.settingsSectionSync,
    hint: (l10n) => l10n.settingsSectionSyncHint,
    rows: [
      SettingsRowSpec(
        rowId: 'syncStatus',
        title: (l10n) => l10n.syncSettingsTileTitle,
      ),
    ],
    body: () => const CloudSyncSectionBody(),
    collapsedByDefault: true,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.appearanceLanguage,
    icon: EnjoyIcons.palette,
    title: (l10n) => l10n.settingsSectionAppearanceLanguage,
    hint: (l10n) => l10n.settingsSectionAppearanceLanguageHint,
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
        rowId: 'displayLanguage',
        title: (l10n) => l10n.settingsAppearanceDisplayLanguage,
      ),
      SettingsRowSpec(
        rowId: 'learningLanguage',
        title: (l10n) => l10n.settingsAppearanceLearningLanguage,
      ),
      SettingsRowSpec(
        rowId: 'nativeLanguage',
        title: (l10n) => l10n.settingsAppearanceNativeLanguage,
      ),
    ],
    body: () => const AppearanceLanguageSectionBody(),
    collapsedByDefault: true,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.aiProviders,
    icon: EnjoyIcons.sparkle,
    title: (l10n) => l10n.settingsSectionAi,
    hint: (l10n) => l10n.settingsSectionAiHint,
    rows: [
      SettingsRowSpec(
        rowId: 'aiProviders',
        title: (l10n) => l10n.settingsAiProvidersTileTitle,
      ),
    ],
    body: () => const AiProvidersSectionBody(),
    collapsedByDefault: true,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.network,
    icon: EnjoyIcons.server,
    title: (l10n) => l10n.settingsSectionNetwork,
    hint: (l10n) => l10n.settingsSectionNetworkHint,
    searchableText: (l10n) => [
      l10n.settingsSectionNetworkHint,
      'proxy',
      'vpn',
      '代理',
    ],
    rows: [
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
    body: () => const NetworkSectionBody(),
    collapsedByDefault: true,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.recording,
    icon: EnjoyIcons.mic,
    title: (l10n) => l10n.settingsSectionRecording,
    hint: (l10n) => l10n.settingsSectionRecordingHint,
    rows: [
      SettingsRowSpec(
        rowId: 'micPicker',
        title: (l10n) => l10n.settingsRecordingMicTitle,
        searchableText: (l10n) => const ['mic', '麦克风'],
      ),
    ],
    body: () => const RecordingSectionBody(),
    collapsedByDefault: true,
  ),
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.keyboardShortcuts,
    icon: EnjoyIcons.keyboard,
    title: (l10n) => l10n.hotkeysSectionKeyboard,
    hint: (l10n) => l10n.hotkeysSectionKeyboardHint,
    isVisible: () => isDesktop,
    rows: [
      SettingsRowSpec(
        rowId: 'openCheatsheet',
        title: (l10n) => l10n.settingsKeyboardOpenCheatsheet,
      ),
      SettingsRowSpec(
        rowId: 'customize',
        title: (l10n) => l10n.settingsKeyboardCustomizeTitle,
      ),
    ],
    body: () => const KeyboardShortcutsSectionBody(),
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
  SettingsSectionSpec(
    sectionId: SettingsSectionIds.about,
    icon: EnjoyIcons.info,
    title: (l10n) => l10n.settingsSectionAbout,
    hint: (l10n) => l10n.settingsSectionAboutHint,
    rows: [
      SettingsRowSpec(
        rowId: 'checkForUpdates',
        title: (l10n) => l10n.settingsCheckForUpdatesTitle,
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
    ],
    body: () => const AboutSectionBody(),
    wrapInCard: false,
    collapsedByDefault: true,
  ),
];

final Map<String, SettingsSectionSpec> _specsById = {
  for (final spec in kSettingsSectionSpecs) spec.sectionId: spec,
};

SettingsSectionSpec? settingsSectionSpecById(String sectionId) =>
    _specsById[sectionId];

final Expando<List<SettingsSearchEntry>> _localizedRegistryCache = Expando(
  'localizedSettingsRegistry',
);

List<SettingsSearchEntry> localizedSettingsRegistry(AppLocalizations l10n) {
  return _localizedRegistryCache[l10n] ??= _buildLocalizedSettingsRegistry(
    l10n,
  );
}

List<SettingsSearchEntry> _buildLocalizedSettingsRegistry(
  AppLocalizations l10n,
) {
  final entries = <SettingsSearchEntry>[];
  for (final d in kSettingsRegistry) {
    final spec = _specsById[d.sectionId];
    if (spec == null) {
      entries.add(SettingsSearchEntry(descriptor: d, title: ''));
      continue;
    }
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
    for (final row in spec.rows) {
      if (row.rowId == d.rowId) {
        title = row.title(l10n);
        searchableText = row.searchableText?.call(l10n) ?? const <String>[];
        break;
      }
    }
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
