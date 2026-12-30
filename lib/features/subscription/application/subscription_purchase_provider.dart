/// External checkout mutations for Pro subscription (prepaid + auto-renew).
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/utils/launch_pay_url.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/subscription/application/external_checkout.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/application/subscription_plans_provider.dart';
import 'package:enjoy_player/features/subscription/application/tier_reconcile_provider.dart';
import 'package:enjoy_player/features/subscription/data/subscription_repository.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_start_result.dart';
import 'package:enjoy_player/features/subscription/domain/payment_processor.dart';
import 'package:enjoy_player/features/subscription/domain/payment_session.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_plan.dart';
import 'package:enjoy_player/features/subscription/domain/purchase_request.dart';

part 'subscription_purchase_provider.g.dart';

SubscriptionTier? _paidTierFromString(String? value) {
  final tier = subscriptionTierFromJson(value);
  if (tier == null || tier == SubscriptionTier.free) return null;
  return tier;
}

@Riverpod(keepAlive: true)
class SubscriptionPurchaseCtrl extends _$SubscriptionPurchaseCtrl {
  @override
  AsyncValue<void> build() {
    ref.watch(accountSessionCtrlProvider);
    return const AsyncData(null);
  }

  Future<T?> _checkout<T>(
    Future<T> Function() request,
    String? Function(T) url,
    String Function(T) resolveTier,
  ) => runExternalCheckout<T>(ref, (value) => state = value, (current) async {
    final register = ref
        .read(tierReconcileCtrlProvider.notifier)
        .prepareSubscriptionCheckout();
    final result = await request();
    if (!current()) return null;
    final tier = resolveTier(result);
    ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.subscriptionPurchaseStarted,
          properties: AnalyticsEvents.purchaseStarted(tier: tier),
        );
    return (
      result: result,
      url: url(result),
      register: () => register(_paidTierFromString(tier)),
    );
  });

  Future<PaymentSession?> purchaseExternal({
    required int months,
    required PaymentProcessor processor,
    required String tier,
  }) => _checkout<PaymentSession>(
    () => ref
        .read(subscriptionRepositoryProvider)
        .purchase(
          PurchaseRequest(months: months, processor: processor, tier: tier),
        ),
    (session) => session.payUrl,
    (_) => tier,
  );

  Future<AutoRenewStartResult?> startAutoRenewExternal({
    required String planId,
  }) => _checkout<AutoRenewStartResult>(
    () =>
        ref.read(subscriptionRepositoryProvider).startAutoRenew(planId: planId),
    (result) => result.payUrl,
    (result) {
      final plans =
          ref.read(subscriptionPlansProvider).value ??
          const <SubscriptionPlan>[];
      return plans
              .where((p) => p.id == planId)
              .map((p) => p.tier)
              .firstOrNull ??
          result.tier;
    },
  );

  Future<void> cancelAutoRenew() async {
    state = const AsyncLoading();
    try {
      final repo = ref.read(subscriptionRepositoryProvider);
      await repo.cancelAutoRenew();
      if (!ref.mounted) return;
      state = const AsyncData(null);
    } catch (e, st) {
      if (ref.mounted) state = AsyncError(e, st);
      rethrow;
    }
  }

  Future<String?> openBillingPortal({String? returnUrl}) async {
    state = const AsyncLoading();
    try {
      final repo = ref.read(subscriptionRepositoryProvider);
      final url = await repo.createPortalSession(returnUrl: returnUrl);
      if (!ref.mounted) return null;
      state = const AsyncData(null);
      await launchPayUrl(url);
      return url;
    } catch (e, st) {
      if (ref.mounted) state = AsyncError(e, st);
      rethrow;
    }
  }
}
