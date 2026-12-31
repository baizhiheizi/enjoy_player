import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_summary.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/data/iap_repository.dart';
import 'package:enjoy_player/features/subscription/domain/iap_verify_result.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/presentation/store_iap_host.dart';
import 'package:enjoy_player/features/subscription/presentation/tier_reconcile_host.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';

import '../../../fakes/fakes.dart';

const _freeProfile = UserProfile(
  id: 'u1',
  email: 'a@b.com',
  name: 'Free',
  subscriptionTier: SubscriptionTier.free,
);
const _proProfile = UserProfile(
  id: 'u1',
  email: 'a@b.com',
  name: 'Pro',
  subscriptionTier: SubscriptionTier.pro,
);
const _proStatus = SubscriptionStatus(
  subscriptionActive: true,
  subscriptionTier: SubscriptionTier.pro,
);
const _liteStatus = SubscriptionStatus(
  subscriptionActive: true,
  subscriptionTier: SubscriptionTier.lite,
);

const _freeTokenStatus = SubscriptionStatus(
  subscriptionActive: false,
  subscriptionTier: SubscriptionTier.free,
  iapAccountToken: '11111111-1111-4111-8111-111111111111',
);

Widget _harness({
  required UserProfile profile,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: [
      authCtrlProvider.overrideWith(
        () => FakeAuthCtrl.signedIn(profile: profile),
      ),
      subscriptionStatusProvider.overrideWith((ref) async => _proStatus),
      ...overrides,
    ],
    child: MaterialApp(
      scaffoldMessengerKey: appScaffoldMessengerKey,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const TierReconcileHost(child: Scaffold(body: SizedBox.expand())),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('celebrates a free -> Pro transition', (tester) async {
    await tester.pumpWidget(_harness(profile: _freeProfile));
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.subscriptionUpgradedToPro), findsOneWidget);
  });

  testWidgets('celebrates a free -> Lite transition', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(profile: _freeProfile),
          ),
          subscriptionStatusProvider.overrideWith((ref) async => _liteStatus),
        ],
        child: MaterialApp(
          scaffoldMessengerKey: appScaffoldMessengerKey,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const TierReconcileHost(
            child: Scaffold(body: SizedBox.expand()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.subscriptionUpgradedToLite), findsOneWidget);
  });

  testWidgets('does not celebrate when already Pro on mount', (tester) async {
    await tester.pumpWidget(_harness(profile: _proProfile));
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.subscriptionUpgradedToPro), findsNothing);
  });

  testWidgets('renders its child unchanged', (tester) async {
    const key = Key('child');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(profile: _proProfile),
          ),
          subscriptionStatusProvider.overrideWith((ref) async => _proStatus),
        ],
        child: MaterialApp(
          scaffoldMessengerKey: appScaffoldMessengerKey,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const TierReconcileHost(
            child: Scaffold(body: Text('body', key: key)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(key), findsOneWidget);
  });

  testWidgets(
    'does not emit duplicate celebration notice when Store IAP subscription upgrade succeeds',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
      });
      final client = FakeStoreIapClient();
      addTearDown(client.dispose);
      final repo = FakeIapRepository(
        nextAppleResult: const IapSubscriptionVerifyResult(
          productId: 'enjoy_pro_yearly',
          transactionId: 'sk2-1',
        ),
      );
      var upgraded = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authCtrlProvider.overrideWith(
              () => FakeAuthCtrl.signedIn(profile: _freeProfile),
            ),
            subscriptionStatusProvider.overrideWith(
              (ref) async => upgraded ? _proStatus : _freeTokenStatus,
            ),
            creditsSummaryProvider.overrideWith(
              (ref) async => const CreditsSummary(
                tier: 'free',
                dailyUsed: 0,
                dailyLimit: 1000,
                dailyRemaining: 1000,
                permanentAvailable: 0,
                resetAt: 0,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            scaffoldMessengerKey: appScaffoldMessengerKey,
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const TierReconcileHost(
              child: StoreIapHost(child: Scaffold(body: SizedBox.expand())),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      upgraded = true;
      client.emit([
        SK2PurchaseDetails(
          productID: 'enjoy_pro_yearly',
          purchaseID: 'sk2-1',
          verificationData: PurchaseVerificationData(
            localVerificationData: 'jws',
            serverVerificationData: 'jws',
            source: 'app_store',
          ),
          transactionDate: '1700000000000',
          status: PurchaseStatus.purchased,
          appAccountToken: '11111111-1111-4111-8111-111111111111',
        )..pendingCompletePurchase = true,
      ]);
      await tester.pump();
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.subscriptionStorePurchaseSuccess), findsOneWidget);
      expect(find.text(l10n.subscriptionUpgradedToPro), findsNothing);
    },
  );
}
