/// Credits packages catalog + purchase checkout.
library;

import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/app_retry_policy.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/subscription/application/external_checkout.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/data/credits_packages_repository.dart';
import 'package:enjoy_player/features/credits/domain/credits_package.dart';
import 'package:enjoy_player/features/subscription/application/tier_reconcile_provider.dart';

part 'credits_packages_provider.g.dart';

final Logger _log = logNamed('credits.packages');

@Riverpod(keepAlive: false, retry: noProviderRetry)
Future<List<CreditsPackage>> creditsPackages(Ref ref) {
  return ref.watch(creditsPackagesRepositoryProvider).listPackages();
}

@Riverpod(keepAlive: true)
class CreditsPackagePurchaseCtrl extends _$CreditsPackagePurchaseCtrl {
  @override
  AsyncValue<void> build() {
    ref.watch(accountSessionCtrlProvider);
    return const AsyncData(null);
  }

  Future<CreditsPackagePurchaseSession?> purchaseExternal({
    required String packageId,
    required int expectedCredits,
  }) => runExternalCheckout<CreditsPackagePurchaseSession>(
    ref,
    (value) => state = value,
    (current) async {
      var baseline = ref
          .read(creditsSummaryProvider)
          .asData
          ?.value
          .permanentAvailable;
      if (baseline == null) {
        for (var attempt = 0; attempt < 3 && baseline == null; attempt++) {
          if (!current()) return null;
          try {
            if (attempt > 0) {
              ref.invalidate(creditsSummaryProvider);
              await Future<void>.delayed(Duration(milliseconds: 150 * attempt));
              if (!current()) return null;
            }
            baseline = (await ref.read(
              creditsSummaryProvider.future,
            )).permanentAvailable;
          } catch (e, st) {
            _log.fine('credits baseline fetch attempt $attempt failed', e, st);
          }
        }
      }

      if (!current()) return null;
      final repo = ref.read(creditsPackagesRepositoryProvider);
      final session = await repo.startPurchase(packageId: packageId);
      return (
        result: session,
        url: session.payUrl,
        register: () => ref
            .read(tierReconcileCtrlProvider.notifier)
            .markPackagePurchasePending(
              packageId: packageId,
              expectedCredits: expectedCredits,
              baselinePermanent: baseline,
            ),
      );
    },
  );
}
