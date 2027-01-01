import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_anki_export_dialog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

VocabularyItem _item(String id, String word) {
  final now = DateTime.utc(2026, 1, 1);
  return VocabularyItem(
    id: id,
    word: word,
    language: 'en',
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

Widget _wrap(Widget child, {required SubscriptionTier tier}) {
  return ProviderScope(
    overrides: [
      currentTierProvider.overrideWithValue(tier),
      subscriptionStatusProvider.overrideWith(
        (ref) async => SubscriptionStatus(
          subscriptionActive: tier != SubscriptionTier.free,
          subscriptionTier: tier,
        ),
      ),
      vocabularyItemsProvider.overrideWith(
        (ref) => Stream.value([_item('1', 'hello'), _item('2', 'world')]),
      ),
    ],
    child: MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('Free tier shows Pro required and upgrade CTA', (tester) async {
    await tester.pumpWidget(
      _wrap(const VocabularyAnkiExportDialog(), tier: SubscriptionTier.free),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Pro'), findsWidgets);
    expect(find.text('Upgrade to Pro'), findsOneWidget);
    expect(find.text('Export'), findsNothing);
  });

  testWidgets('Pro tier shows filters and export action', (tester) async {
    await tester.pumpWidget(
      _wrap(const VocabularyAnkiExportDialog(), tier: SubscriptionTier.pro),
    );
    await tester.pumpAndSettle();

    expect(find.text('Export'), findsOneWidget);
    expect(find.textContaining('richer'), findsOneWidget);
    expect(find.text('2 words ready to export'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nomatch');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('No items to export'), findsOneWidget);
    final exportBtn = tester.widget<EnjoyButton>(
      find.widgetWithText(EnjoyButton, 'Export'),
    );
    expect(exportBtn.onPressed, isNull);
  });

  testWidgets(
    'shows Pro required notice when export runs after losing paid access',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final statusCompleter = Completer<SubscriptionStatus>();
      addTearDown(() {
        if (!statusCompleter.isCompleted) {
          statusCompleter.complete(
            const SubscriptionStatus(
              subscriptionActive: false,
              subscriptionTier: SubscriptionTier.free,
            ),
          );
        }
      });
      final container = ProviderContainer(
        overrides: [
          currentTierProvider.overrideWithValue(SubscriptionTier.pro),
          subscriptionStatusProvider.overrideWith(
            (ref) => statusCompleter.future,
          ),
          vocabularyRepositoryProvider.overrideWithValue(
            VocabularyRepository(db),
          ),
          vocabularyItemsProvider.overrideWith(
            (ref) => Stream.value([_item('1', 'hello')]),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: VocabularyAnkiExportDialog()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Export'), findsOneWidget);

      statusCompleter.complete(
        const SubscriptionStatus(
          subscriptionActive: false,
          subscriptionTier: SubscriptionTier.free,
        ),
      );
      await container.read(subscriptionStatusProvider.future);
      expect(
        container.read(subscriptionStatusProvider).value?.isPaidTier,
        isFalse,
      );

      await tester.tap(find.text('Export'));
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Pro required'), findsOneWidget);

      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'mobile sheet shows Pro badge, clearable search field, and fits footer row at large text scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.6),
          ),
          child: _wrap(
            const VocabularyAnkiExportDialog(isSheet: true),
            tier: SubscriptionTier.pro,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(EnjoyTierBadge), findsOneWidget);
      expect(
        find.byKey(const ValueKey('anki-export-search-clear')),
        findsNothing,
      );

      await tester.enterText(find.byType(TextField), 'nomatch');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('No items to export'), findsOneWidget);

      final clearBtn = find.byKey(const ValueKey('anki-export-search-clear'));
      expect(clearBtn, findsOneWidget);
      await tester.tap(clearBtn);
      await tester.pump();

      expect(find.text('2 words ready to export'), findsOneWidget);
      expect(clearBtn, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'free-tier mobile sheet keeps upgrade CTA visible and tappable at 320px and 1.6x text scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () =>
                      unawaited(showVocabularyAnkiExportDialog(context)),
                  child: const Text('open-export'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: kSubscriptionRoutePath,
            builder: (context, state) =>
                const Scaffold(body: Text('subscription-page')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentTierProvider.overrideWithValue(SubscriptionTier.free),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
            vocabularyItemsProvider.overrideWith(
              (ref) => Stream.value([_item('1', 'hello')]),
            ),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.6),
            ),
            child: MaterialApp.router(
              routerConfig: router,
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('open-export'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(EnjoyTierBadge), findsOneWidget);

      final upgradeBtn = find.widgetWithText(EnjoyButton, 'Upgrade to Pro');
      expect(upgradeBtn, findsOneWidget);
      expect(upgradeBtn.hitTestable(), findsOneWidget);
      await tester.tap(upgradeBtn);
      await tester.pumpAndSettle();

      expect(find.text('subscription-page'), findsOneWidget);
    },
  );
}
