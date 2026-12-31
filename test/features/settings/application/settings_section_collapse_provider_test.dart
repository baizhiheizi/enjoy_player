import 'package:enjoy_player/features/settings/application/settings_section_collapse_provider.dart';
import 'package:enjoy_player/features/settings/domain/settings_search_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('settingsSectionCollapseProvider', () {
    test('seeds collapsed state from the registry defaults', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final state = container.read(settingsSectionCollapseProvider);

      expect(state[SettingsSectionIds.developer], isTrue);
      expect(state[SettingsSectionIds.privacyAbout], isTrue);
      expect(state[SettingsSectionIds.syncServices], isTrue);
      expect(state[SettingsSectionIds.learningLanguage], isTrue);
      expect(state[SettingsSectionIds.appearanceDevice], isTrue);
      expect(state[SettingsSectionIds.accountSecurity], isFalse);
      expect(
        state.keys,
        unorderedEquals(
          kSettingsRegistry
              .where((d) => d.isSectionHeader)
              .map((d) => d.sectionId),
        ),
      );
    });

    test('toggle flips only the targeted section', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(settingsSectionCollapseProvider.notifier);

      notifier.toggle(SettingsSectionIds.developer);

      final state = container.read(settingsSectionCollapseProvider);
      expect(state[SettingsSectionIds.developer], isFalse);
      expect(state[SettingsSectionIds.privacyAbout], isTrue);
    });

    test('setCollapsed is idempotent and only notifies on change', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(settingsSectionCollapseProvider.notifier);

      var notifications = 0;
      container.listen(
        settingsSectionCollapseProvider,
        (previous, next) => notifications++,
      );

      notifier.setCollapsed(SettingsSectionIds.privacyAbout, true);
      expect(notifications, 0);

      notifier.setCollapsed(SettingsSectionIds.privacyAbout, false);
      expect(notifications, 1);
      expect(notifier.isCollapsed(SettingsSectionIds.privacyAbout), isFalse);
    });
  });
}
