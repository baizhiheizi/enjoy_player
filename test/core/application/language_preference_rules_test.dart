import 'package:enjoy_player/core/application/language_preference_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('isDisplayConsistentWithLanguages', () {
    test('matches learning or native by primary language subtag', () {
      expect(
        isDisplayConsistentWithLanguages(
          displayLocale: const Locale('en', 'US'),
          learningTag: 'en-GB',
          nativeTag: 'zh-CN',
        ),
        isTrue,
      );
      expect(
        isDisplayConsistentWithLanguages(
          displayLocale: const Locale('ar', 'EG'),
          learningTag: 'en-US',
          nativeTag: 'ar-SA',
        ),
        isTrue,
      );
      expect(
        isDisplayConsistentWithLanguages(
          displayLocale: const Locale('ja', 'JP'),
          learningTag: 'en-US',
          nativeTag: 'zh-CN',
        ),
        isFalse,
      );
    });
  });

  group('resolveFirstRunNativeLanguage', () {
    test(
      'uses display locale when supported native and distinct from learning',
      () {
        expect(
          resolveFirstRunNativeLanguage(
            displayLocale: const Locale('ja', 'JP'),
            learningLanguage: 'en-US',
          ),
          'ja-JP',
        );
        expect(
          resolveFirstRunNativeLanguage(
            displayLocale: const Locale('ko', 'KR'),
            learningLanguage: 'en-US',
          ),
          'ko-KR',
        );
        expect(
          resolveFirstRunNativeLanguage(
            displayLocale: const Locale('ar', 'EG'),
            learningLanguage: 'en-US',
          ),
          'ar-EG',
        );
      },
    );

    test(
      'falls back to coerceNativeIfEqualsLearning when display matches learning',
      () {
        expect(
          resolveFirstRunNativeLanguage(
            displayLocale: const Locale('en', 'US'),
            learningLanguage: 'en-US',
          ),
          'zh-CN',
        );
        expect(
          resolveFirstRunNativeLanguage(
            displayLocale: const Locale('ja', 'JP'),
            learningLanguage: 'ja-JP',
          ),
          'en-US',
        );
      },
    );
  });

  group('planDisplayLanguageChange', () {
    test('needs no confirmation when picking learning or native language', () {
      final toLearning = planDisplayLanguageChange(
        currentLocale: const Locale('zh', 'CN'),
        currentLearning: 'en-GB',
        currentNative: 'zh-CN',
        pickedDisplayTag: 'en-US',
      );
      expect(toLearning.needsConfirmation, isFalse);
      expect(toLearning.nextLocale, const Locale('en', 'US'));
      expect(toLearning.nextNativeLanguage, 'zh-CN');

      final toNative = planDisplayLanguageChange(
        currentLocale: const Locale('en', 'US'),
        currentLearning: 'en-US',
        currentNative: 'ar-SA',
        pickedDisplayTag: 'ar-EG',
      );
      expect(toNative.needsConfirmation, isFalse);
      expect(toNative.nextLocale, const Locale('ar', 'EG'));
      expect(toNative.nextNativeLanguage, 'ar-SA');
    });

    test('syncs native when picking a third display language', () {
      final plan = planDisplayLanguageChange(
        currentLocale: const Locale('zh', 'CN'),
        currentLearning: 'en-US',
        currentNative: 'zh-CN',
        pickedDisplayTag: 'ja-JP',
      );
      expect(plan.needsConfirmation, isTrue);
      expect(plan.syncKind, LanguageChangeSyncKind.displaySyncsNative);
      expect(plan.nextLocale, const Locale('ja', 'JP'));
      expect(plan.nextLearningLanguage, 'en-US');
      expect(plan.nextNativeLanguage, 'ja-JP');
    });

    test(
      'converges a legacy three-language state when picking a third display',
      () {
        final plan = planDisplayLanguageChange(
          currentLocale: const Locale('ar', 'EG'),
          currentLearning: 'fr-FR',
          currentNative: 'zh-CN',
          pickedDisplayTag: 'ko-KR',
        );
        expect(plan.needsConfirmation, isTrue);
        expect(plan.syncKind, LanguageChangeSyncKind.displaySyncsNative);
        expect(plan.nextLocale, const Locale('ko', 'KR'));
        expect(plan.nextLearningLanguage, 'fr-FR');
        expect(plan.nextNativeLanguage, 'ko-KR');
      },
    );
  });

  group('planNativeLanguageChange', () {
    test('needs no confirmation when display matches learning', () {
      final plan = planNativeLanguageChange(
        currentLocale: const Locale('en', 'US'),
        currentLearning: 'en-GB',
        currentNative: 'zh-CN',
        pickedNativeTag: 'ko-KR',
      );
      expect(plan.needsConfirmation, isFalse);
      expect(plan.nextLocale, const Locale('en', 'US'));
      expect(plan.nextNativeLanguage, 'ko-KR');
    });

    test(
      'needs no confirmation when staying on same primary (ar-EG -> ar-SA)',
      () {
        final plan = planNativeLanguageChange(
          currentLocale: const Locale('ar', 'EG'),
          currentLearning: 'en-US',
          currentNative: 'ar-EG',
          pickedNativeTag: 'ar-SA',
        );
        expect(plan.needsConfirmation, isFalse);
        expect(plan.nextLocale, const Locale('ar', 'EG'));
        expect(plan.nextNativeLanguage, 'ar-SA');
      },
    );

    test(
      'syncs display to native when display would become a third language',
      () {
        final plan = planNativeLanguageChange(
          currentLocale: const Locale('zh', 'CN'),
          currentLearning: 'en-US',
          currentNative: 'zh-CN',
          pickedNativeTag: 'ja-JP',
        );
        expect(plan.needsConfirmation, isTrue);
        expect(plan.syncKind, LanguageChangeSyncKind.nativeSyncsDisplay);
        expect(plan.nextLocale, const Locale('ja', 'JP'));
        expect(plan.nextLearningLanguage, 'en-US');
        expect(plan.nextNativeLanguage, 'ja-JP');
      },
    );
  });

  group('planLearningLanguageChange', () {
    test('needs no confirmation when display still matches native', () {
      final plan = planLearningLanguageChange(
        currentLocale: const Locale('zh', 'CN'),
        currentLearning: 'en-US',
        currentNative: 'zh-CN',
        pickedLearningTag: 'fr-FR',
      );
      expect(plan.needsConfirmation, isFalse);
      expect(plan.nextLocale, const Locale('zh', 'CN'));
      expect(plan.nextLearningLanguage, 'fr-FR');
      expect(plan.nextNativeLanguage, 'zh-CN');
    });

    test(
      'syncs display to native when immersion display becomes third language',
      () {
        final plan = planLearningLanguageChange(
          currentLocale: const Locale('en', 'US'),
          currentLearning: 'en-US',
          currentNative: 'zh-CN',
          pickedLearningTag: 'fr-FR',
        );
        expect(plan.needsConfirmation, isTrue);
        expect(
          plan.syncKind,
          LanguageChangeSyncKind.learningSyncsDisplayToNative,
        );
        expect(plan.nextLocale, const Locale('zh', 'CN'));
        expect(plan.nextLearningLanguage, 'fr-FR');
        expect(plan.nextNativeLanguage, 'zh-CN');
      },
    );

    test('coerces native when new learning equals old native', () {
      final plan = planLearningLanguageChange(
        currentLocale: const Locale('ja', 'JP'),
        currentLearning: 'en-US',
        currentNative: 'ja-JP',
        pickedLearningTag: 'ja-JP',
      );
      expect(plan.needsConfirmation, isFalse);
      expect(plan.nextLocale, const Locale('ja', 'JP'));
      expect(plan.nextLearningLanguage, 'ja-JP');
      expect(plan.nextNativeLanguage, 'en-US');
    });
  });
}
