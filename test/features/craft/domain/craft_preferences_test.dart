import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';

void main() {
  group('CraftPreferences defaults', () {
    test('toJson emits v1 with defaults and omits empty fields', () {
      final json = CraftPreferences.defaults.toJson();
      expect(json['v'], 1);
      expect(json.containsKey('voices'), isFalse);
      expect(json.containsKey('showIpa'), isFalse);
      expect(json.containsKey('reviewBeforeCraft'), isFalse);
    });

    test('fromJson of an empty map yields defaults', () {
      expect(CraftPreferences.fromJson(const {}), CraftPreferences.defaults);
    });
  });

  group('CraftPreferences round-trip', () {
    test('preserves every field', () {
      const prefs = CraftPreferences(
        voices: {'en': 'en-US-GuyNeural', 'ja': 'ja-JP-NanamiNeural'},
        showIpa: false,
        reviewBeforeCraft: true,
      );
      final decoded = CraftPreferences.fromJson(prefs.toJson());
      expect(decoded, prefs);
      expect(decoded.showIpa, isFalse);
      expect(decoded.reviewBeforeCraft, isTrue);
    });

    test(
      'defaults showIpa to true and reviewBeforeCraft to false when omitted',
      () {
        final decoded = CraftPreferences.fromJson(const {'v': 1});
        expect(decoded.showIpa, isTrue);
        expect(decoded.reviewBeforeCraft, isFalse);
      },
    );

    test('drops an empty voices map on encode', () {
      final json = CraftPreferences.defaults.toJson();
      expect(json.containsKey('voices'), isFalse);
    });
  });

  group('CraftPreferences.fromJson fallbacks', () {
    test('foreign schema version ignores the whole blob', () {
      expect(
        CraftPreferences.fromJson(const {
          'v': 2,
          'voices': {'en': 'en-US-GuyNeural'},
          'showIpa': false,
        }),
        CraftPreferences.defaults,
      );
      expect(
        CraftPreferences.fromJson(const {'showIpa': false}),
        CraftPreferences.defaults,
      );
    });

    test('ignores legacy v1 keys while keeping active fields', () {
      final prefs = CraftPreferences.fromJson(const {
        'v': 1,
        'screenMode': 'advanced',
        'expressStyle': 'casual',
        'advancedStyle': 'formal',
        'customPrompt': 'x',
        'voices': {'en': 'en-US-GuyNeural'},
        'showIpa': false,
      });
      expect(
        prefs,
        const CraftPreferences(
          voices: {'en': 'en-US-GuyNeural'},
          showIpa: false,
        ),
      );
    });

    test('ill-typed fields fall back instead of throwing', () {
      final prefs = CraftPreferences.fromJson(const {
        'v': 1,
        'voices': 'nope',
        'showIpa': 'yes',
      });
      expect(prefs, CraftPreferences.defaults);
    });
  });

  group('CraftPreferences voice validation', () {
    test('keeps valid voice entries including non-legacy and Pro voices', () {
      final prefs = CraftPreferences.fromJson(const {
        'v': 1,
        'voices': {
          'en': 'en-US-Andrew:DragonHDLatestNeural',
          'ja': 'en-US-AvaMultilingualNeural',
          'fr': 'provider-custom-voice-id',
        },
      });
      expect(prefs.voices, {
        'en': 'en-US-Andrew:DragonHDLatestNeural',
        'ja': 'en-US-AvaMultilingualNeural',
        'fr': 'provider-custom-voice-id',
      });
    });

    test('drops empty or whitespace-only keys and voice ids', () {
      final prefs = CraftPreferences.fromJson(const {
        'v': 1,
        'voices': {
          '': 'en-US-GuyNeural',
          '   ': 'en-US-GuyNeural',
          'en': '',
          'ja': '   ',
        },
      });
      expect(prefs.voices, isEmpty);
    });

    test('normalizes uppercase keys and trims surrounding whitespace', () {
      final prefs = CraftPreferences.fromJson(const {
        'v': 1,
        'voices': {' EN ': ' en-US-GuyNeural '},
      });
      expect(prefs.voices, {'en': 'en-US-GuyNeural'});
    });

    test('ignores non-string entries', () {
      final prefs = CraftPreferences.fromJson(const {
        'v': 1,
        'voices': {'en': 42, 7: 'en-US-GuyNeural'},
      });
      expect(prefs.voices, isEmpty);
    });
  });
}
