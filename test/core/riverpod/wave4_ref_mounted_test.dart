import 'dart:async';

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/subscription_api.dart';
import 'package:enjoy_player/features/onboarding/application/onboarding_controller.dart';
import 'package:enjoy_player/features/onboarding/application/onboarding_progress_provider.dart';
import 'package:enjoy_player/features/onboarding/domain/tip_eligibility.dart';
import 'package:enjoy_player/features/onboarding/domain/tip_progress.dart';
import 'package:enjoy_player/features/subscription/application/subscription_purchase_provider.dart';
import 'package:enjoy_player/features/subscription/data/subscription_repository.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _GatedSubscriptionRepository extends SubscriptionRepository {
  _GatedSubscriptionRepository()
    : super(
        SubscriptionApi(
          ApiClient(
            httpClient: http.Client(),
            getBaseUrl: () async => 'https://enjoy.example',
            getAccessToken: () async => null,
          ),
        ),
      );

  final Completer<AutoRenewBilling> cancelGate = Completer<AutoRenewBilling>();
  final Completer<String?> portalGate = Completer<String?>();

  @override
  Future<AutoRenewBilling> cancelAutoRenew() => cancelGate.future;

  @override
  Future<String?> createPortalSession({String? returnUrl}) => portalGate.future;
}

class _GatedOnboardingProgress extends OnboardingProgress {
  final Completer<TipProgressSnapshot> gate = Completer<TipProgressSnapshot>();

  @override
  Future<TipProgressSnapshot> build() => gate.future;
}

class _GatedTranscriptRepository extends TranscriptRepository {
  _GatedTranscriptRepository(super.db);

  final Completer<TranscriptResolveResult> resolveGate =
      Completer<TranscriptResolveResult>();

  @override
  Future<TranscriptFetchStateRow?> readCloudFetchState(String mediaId) async =>
      null;

  @override
  Future<bool> isCloudFetchSkippable(String mediaId) async => false;

  @override
  Future<TranscriptResolveResult> resolveOnOpen(
    String mediaId, {
    bool forceCloud = false,
    bool fetchCloud = false,
    bool bypassCache = false,
    bool preferVideoLanguagePrimary = false,
    String? nativeLanguage,
    String? learningLanguage,
  }) => resolveGate.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ref.mounted guards after mid-flight dispose', () {
    test(
      'SubscriptionPurchaseCtrl.cancelAutoRenew tolerates mid-flight dispose',
      () async {
        final repo = _GatedSubscriptionRepository();
        final container = ProviderContainer(
          overrides: [subscriptionRepositoryProvider.overrideWithValue(repo)],
        );

        final ctrl = container.read(subscriptionPurchaseCtrlProvider.notifier);
        final future = ctrl.cancelAutoRenew();
        container.dispose();
        repo.cancelGate.complete(
          const AutoRenewBilling(
            active: false,
            status: 'canceled',
            autoRenew: false,
            cancelAtPeriodEnd: true,
            provider: 'stripe',
            tier: 'pro',
            interval: 'month',
          ),
        );

        await future;
      },
    );

    test(
      'SubscriptionPurchaseCtrl.openBillingPortal returns null if disposed mid-flight',
      () async {
        final repo = _GatedSubscriptionRepository();
        final container = ProviderContainer(
          overrides: [subscriptionRepositoryProvider.overrideWithValue(repo)],
        );

        final ctrl = container.read(subscriptionPurchaseCtrlProvider.notifier);
        final future = ctrl.openBillingPortal();
        container.dispose();
        repo.portalGate.complete('https://billing.example/portal');

        expect(await future, isNull);
      },
    );

    test(
      'OnboardingController.tryStartHomeEntries tolerates mid-flight dispose',
      () async {
        final progress = _GatedOnboardingProgress();
        final container = ProviderContainer(
          overrides: [onboardingProgressProvider.overrideWith(() => progress)],
        );

        final ctrl = container.read(onboardingControllerProvider.notifier);
        final future = ctrl.tryStartHomeEntries(
          const TriggerContext(routePath: '/'),
        );
        container.dispose();
        progress.gate.complete(const TipProgressSnapshot());

        await future;
      },
    );
  });

  group('TranscriptFetchCtrl autoDispose with in-flight keepAlive', () {
    test(
      'stays alive during resolveOnOpen and disposes once complete',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final repo = _GatedTranscriptRepository(db);
        final container = ProviderContainer(
          overrides: [transcriptRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        final sub = container.listen(
          transcriptFetchCtrlProvider('m1'),
          (_, _) {},
        );

        final ctrl = container.read(transcriptFetchCtrlProvider('m1').notifier);
        final fetchFuture = ctrl.refreshFromCloud(signedIn: true);
        await Future<void>.delayed(Duration.zero);

        sub.close();
        await Future<void>.delayed(Duration.zero);
        expect(
          container.read(transcriptFetchCtrlProvider('m1').exists),
          isTrue,
        );

        repo.resolveGate.complete(
          const TranscriptResolveResult(hasTracks: true),
        );
        await fetchFuture;
        await Future<void>.delayed(Duration.zero);

        expect(
          container.read(transcriptFetchCtrlProvider('m1').exists),
          isFalse,
        );
      },
    );
  });
}
