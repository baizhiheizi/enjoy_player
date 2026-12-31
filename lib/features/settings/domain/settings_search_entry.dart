/// Discoverable Settings entries — section registry, search matching.
///
/// Pure/UI-free: backs the search index, the two-pane rail, and the
/// single-column default-collapse state (see docs/features/settings.md).
library;

/// Stable section identifiers, in Settings hub display order.
abstract final class SettingsSectionIds {
  static const account = 'account';
  static const cloudSync = 'cloudSync';
  static const appearanceLanguage = 'appearanceLanguage';
  static const aiProviders = 'aiProviders';
  static const network = 'network';
  static const recording = 'recording';
  static const keyboardShortcuts = 'keyboardShortcuts';
  static const developer = 'developer';
  static const about = 'about';
}

/// Identity of one section header or row, before localization.
class SettingsEntryDescriptor {
  const SettingsEntryDescriptor({
    required this.sectionId,
    this.rowId,
    this.collapsedByDefault = false,
  });

  final String sectionId;
  final String? rowId;
  final bool collapsedByDefault;

  bool get isSectionHeader => rowId == null;
}

/// A localized, searchable entry — one per [SettingsEntryDescriptor].
class SettingsSearchEntry {
  const SettingsSearchEntry({
    required this.descriptor,
    required this.title,
    this.keywords = const [],
  });

  final SettingsEntryDescriptor descriptor;
  final String title;
  final List<String> keywords;

  String get sectionId => descriptor.sectionId;
  String? get rowId => descriptor.rowId;
  bool get isSectionHeader => descriptor.isSectionHeader;
}

/// Case-insensitive substring match of [query] against each entry's title
/// and keywords. A blank [query] returns [entries] unfiltered.
List<SettingsSearchEntry> filterSettingsEntries(
  String query,
  List<SettingsSearchEntry> entries,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return entries;
  return entries
      .where((e) {
        if (e.title.toLowerCase().contains(q)) return true;
        for (final k in e.keywords) {
          if (k.toLowerCase().contains(q)) return true;
        }
        return false;
      })
      .toList(growable: false);
}

/// Single source of truth for what is discoverable in Settings.
const List<SettingsEntryDescriptor> kSettingsRegistry = [
  SettingsEntryDescriptor(sectionId: SettingsSectionIds.account),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.account,
    rowId: 'editProfile',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.account,
    rowId: 'subscription',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.account,
    rowId: 'creditsUsage',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.account,
    rowId: 'signOut',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.cloudSync,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.cloudSync,
    rowId: 'syncStatus',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.appearanceLanguage,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.appearanceLanguage,
    rowId: 'theme',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.appearanceLanguage,
    rowId: 'displayLanguage',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.appearanceLanguage,
    rowId: 'learningLanguage',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.appearanceLanguage,
    rowId: 'nativeLanguage',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.aiProviders,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.aiProviders,
    rowId: 'aiProviders',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.network,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.network,
    rowId: 'proxyMode',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.network,
    rowId: 'testConnection',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.recording,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.recording,
    rowId: 'micPicker',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.keyboardShortcuts,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.keyboardShortcuts,
    rowId: 'openCheatsheet',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.keyboardShortcuts,
    rowId: 'customize',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.developer,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.developer,
    rowId: 'apiBaseUrl',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.developer,
    rowId: 'aiApiBaseUrl',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.developer,
    rowId: 'aiPlayground',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.about,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.about,
    rowId: 'checkForUpdates',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.about,
    rowId: 'resetProductTips',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.about,
    rowId: 'diagnosticLogging',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.about,
    rowId: 'exportDiagnostics',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.about,
    rowId: 'openSource',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.about,
    rowId: 'contact',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.about,
    rowId: 'analyticsCapture',
    collapsedByDefault: true,
  ),
];
