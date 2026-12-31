/// Discoverable Settings entries — section registry, search matching.
///
/// Pure/UI-free: backs the search index, the two-pane rail, and the
/// single-column default-collapse state (see docs/features/settings.md).
library;

/// Stable section identifiers, in Settings hub display order.
abstract final class SettingsSectionIds {
  static const learningLanguage = 'learningLanguage';
  static const appearanceDevice = 'appearanceDevice';
  static const syncServices = 'syncServices';
  static const accountSecurity = 'accountSecurity';
  static const privacyAbout = 'privacyAbout';
  static const developer = 'developer';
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
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.learningLanguage,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.learningLanguage,
    rowId: 'dailyGoal',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.learningLanguage,
    rowId: 'learningLanguage',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.learningLanguage,
    rowId: 'nativeLanguage',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.learningLanguage,
    rowId: 'displayLanguage',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.appearanceDevice,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.appearanceDevice,
    rowId: 'theme',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.appearanceDevice,
    rowId: 'micPicker',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.appearanceDevice,
    rowId: 'openCheatsheet',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.appearanceDevice,
    rowId: 'customize',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.syncServices,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.syncServices,
    rowId: 'syncStatus',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.syncServices,
    rowId: 'aiProviders',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.syncServices,
    rowId: 'proxyMode',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.syncServices,
    rowId: 'testConnection',
  ),
  SettingsEntryDescriptor(sectionId: SettingsSectionIds.accountSecurity),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.accountSecurity,
    rowId: 'editProfile',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.accountSecurity,
    rowId: 'signOut',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.accountSecurity,
    rowId: 'deleteAccount',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.privacyAbout,
    collapsedByDefault: true,
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.privacyAbout,
    rowId: 'analyticsCapture',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.privacyAbout,
    rowId: 'diagnosticsTips',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.privacyAbout,
    rowId: 'diagnosticLogging',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.privacyAbout,
    rowId: 'exportDiagnostics',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.privacyAbout,
    rowId: 'resetProductTips',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.privacyAbout,
    rowId: 'checkForUpdates',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.privacyAbout,
    rowId: 'openSource',
  ),
  SettingsEntryDescriptor(
    sectionId: SettingsSectionIds.privacyAbout,
    rowId: 'contact',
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
];
