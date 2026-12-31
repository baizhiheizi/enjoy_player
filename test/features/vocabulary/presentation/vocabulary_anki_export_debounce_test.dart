import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_anki_export_dialog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

VocabularyItem _item(String id, String word, {String language = 'en'}) {
  final now = DateTime.utc(2026, 1, 1);
  return VocabularyItem(
    id: id,
    word: word,
    language: language,
    targetLanguage: 'zh',
    status: VocabularyStatus.learning,
    easeFactor: 2.5,
    interval: 1,
    nextReviewAt: now,
    reviewsCount: 1,
    contextsCount: 1,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  testWidgets(
    'search query debounces 150ms before re-filtering vocabulary items',
    (tester) async {
      final items = [
        _item('1', 'alpha', language: 'en'),
        _item('2', 'beta', language: 'fr'),
        _item('3', 'alpine', language: 'en'),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentTierProvider.overrideWithValue(SubscriptionTier.pro),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.pro,
              ),
            ),
            vocabularyItemsProvider.overrideWith((ref) => Stream.value(items)),
          ],
          child: const MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: VocabularyAnkiExportDialog()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3 words ready to export'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'alp');
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('3 words ready to export'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('2 words ready to export'), findsOneWidget);
    },
  );

  testWidgets(
    'cancels pending search debounce cleanly when dialog is dismissed',
    (tester) async {
      final items = [_item('1', 'hello'), _item('2', 'world')];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentTierProvider.overrideWithValue(SubscriptionTier.pro),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.pro,
              ),
            ),
            vocabularyItemsProvider.overrideWith((ref) => Stream.value(items)),
          ],
          child: const MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: VocabularyAnkiExportDialog()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'hel');
      await tester.pump(const Duration(milliseconds: 40));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    },
  );
}
