/// Stateful body of the unified purchase modal: owns the selected payment
/// path, prepaid duration and processor, and dispatches both purchase flows.
library;

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/application/subscription_plans_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_purchase_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/payment_processor.dart';
import 'package:enjoy_player/features/subscription/domain/purchase_request.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_plan.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/payment_path_selector.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/plans_unavailable_view.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/purchase_panels.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/purchase_sheet_helpers.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/subscription_duration_selector.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class UnifiedPurchaseSheetBody extends ConsumerStatefulWidget {
  const UnifiedPurchaseSheetBody({
    required this.initialTier,
    required this.initialInterval,
    super.key,
  });

  final SubscriptionTier initialTier;
  final CatalogInterval initialInterval;

  @override
  ConsumerState<UnifiedPurchaseSheetBody> createState() =>
      UnifiedPurchaseSheetBodyState();
}

class UnifiedPurchaseSheetBodyState
    extends ConsumerState<UnifiedPurchaseSheetBody> {
  late PaymentPath _path;
  late int _months;
  late PaymentProcessor _processor;
  bool _durationValid = true;

  int get _minMonths => widget.initialTier == SubscriptionTier.lite
      ? kSubscriptionSeasonMonths
      : kSubscriptionMinCustomMonths;

  @override
  void initState() {
    super.initState();
    _path = PaymentPath.autoRenew;
    _months = widget.initialInterval == CatalogInterval.year
        ? kSubscriptionYearMonths
        : _minMonths;
    _processor = PaymentProcessor.stripe;
  }

  double? _prepaidTotal(List<SubscriptionPlan> plans) {
    final unit = prepaidUnitPriceForTier(plans, widget.initialTier.name);
    if (unit == null) return null;
    return _months * unit;
  }

  Future<void> _startAutoRenew(SubscriptionPlan plan) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final result = await ref
          .read(subscriptionPurchaseCtrlProvider.notifier)
          .startAutoRenewExternal(planId: plan.id);
      if (!mounted || result == null) return;
      Navigator.pop(context);
      AppNotice.info(context, l10n.subscriptionRedirectingToPayment);
    } catch (e) {
      if (!mounted) return;
      showPurchaseErrorNotice(
        context,
        e,
        l10n,
        fallback: l10n.subscriptionPurchaseFailed,
        conflictFallback: l10n.subscriptionAutoRenewConflict,
      );
    }
  }

  Future<void> _startPrepaidPurchase() async {
    if (!_durationValid) return;
    final l10n = AppLocalizations.of(context)!;
    try {
      final result = await ref
          .read(subscriptionPurchaseCtrlProvider.notifier)
          .purchaseExternal(
            months: _months,
            processor: _processor,
            tier: widget.initialTier.name,
          );
      if (!mounted || result == null) return;
      Navigator.pop(context);
      AppNotice.info(context, l10n.subscriptionRedirectingToPayment);
    } catch (e) {
      if (!mounted) return;
      showPurchaseErrorNotice(
        context,
        e,
        l10n,
        fallback: l10n.subscriptionPurchaseFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final isCompact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final plansAsync = ref.watch(subscriptionPlansProvider);
    final busy = ref.watch(subscriptionPurchaseCtrlProvider).isLoading;
    final status = ref.watch(subscriptionStatusViewProvider).value;
    final hasActiveAutoRenew =
        (status?.hasActiveAutoRenewPlan ?? false) ||
        (status?.hasActiveStoreManagedPlan ?? false);

    final interval = widget.initialInterval;
    final intervalLabel = interval == CatalogInterval.year
        ? l10n.subscriptionAutoRenewYearly
        : l10n.subscriptionAutoRenewMonthly;
    final tierLabel = widget.initialTier == SubscriptionTier.lite
        ? l10n.subscriptionTierLiteName
        : l10n.subscriptionTierProName;

    final selectedPlan = plansAsync.maybeWhen(
      data: (plans) => plans.isEmpty
          ? null
          : resolveCatalogPlan(plans, interval, widget.initialTier),
      orElse: () => null,
    );
    final monthlyPlan = plansAsync.maybeWhen(
      data: (plans) => plans.isEmpty
          ? null
          : resolveCatalogPlan(
              plans,
              CatalogInterval.month,
              widget.initialTier,
            ),
      orElse: () => null,
    );
    final plansLoadedNonEmpty = plansAsync.maybeWhen(
      data: (plans) => plans.isNotEmpty,
      orElse: () => false,
    );
    final currency =
        selectedPlan?.currency ??
        monthlyPlan?.currency ??
        plansAsync.maybeWhen(
          data: (plans) => plans.firstOrNull?.currency,
          orElse: () => null,
        ) ??
        'USD';

    final unitPrice = plansAsync.maybeWhen(
      data: (plans) => prepaidUnitPriceForTier(plans, widget.initialTier.name),
      orElse: () => null,
    );
    final prepaidTotal = plansAsync.maybeWhen(
      data: _prepaidTotal,
      orElse: () => null,
    );

    return SafeArea(
      top: !isCompact,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            t.space20,
            isCompact ? 0 : t.space20,
            t.space20,
            t.space24 + keyboardInset,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isCompact) const PaddedSheetDragHandle(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        l10n.subscriptionPurchaseModalUnifiedTitle(
                          tierLabel,
                          intervalLabel,
                        ),
                        style: enjoyDisplayStyle(
                          context,
                          size: 24,
                          color: t.ink,
                          height: 1.2,
                        ),
                      ),
                    ),
                    if (!isCompact) ...[
                      SizedBox(width: t.space12),
                      EnjoyIconButton(
                        icon: EnjoyIcons.close,
                        variant: EnjoyButtonVariant.ghost,
                        tooltip: MaterialLocalizations.of(context)
                            .closeButtonTooltip,
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: t.space4),
                Text(
                  l10n.subscriptionPurchaseModalUnifiedDescription,
                  style: tt.bodyMedium?.copyWith(color: t.ink3),
                ),
                SizedBox(height: t.space16),
                if (hasActiveAutoRenew) ...[
                  const ActiveAutoRenewWarning(),
                  SizedBox(height: t.space16),
                ],
                plansAsync.when(
                  data: (plans) {
                    if (plans.isEmpty) {
                      return PlansUnavailableView(
                        onRetry: () =>
                            ref.invalidate(subscriptionPlansProvider),
                      );
                    }
                    return PaymentPathSelector(
                      selected: _path,
                      intervalLabel: intervalLabel,
                      plan: selectedPlan,
                      unitPrice: unitPrice,
                      currency: currency,
                      onChanged: busy
                          ? null
                          : (path) => setState(() {
                              _path = path;
                              if (path == PaymentPath.autoRenew) {
                                _durationValid = true;
                              }
                            }),
                    );
                  },
                  loading: () => const PlansLoadingPlaceholder(),
                  error: (_, _) => PlansUnavailableView(
                    onRetry: () => ref.invalidate(subscriptionPlansProvider),
                  ),
                ),
                SizedBox(height: t.space16),
                if (plansLoadedNonEmpty)
                  if (_path == PaymentPath.autoRenew)
                    AutoRenewPanel(
                      busy: busy,
                      blocked: hasActiveAutoRenew,
                      plan: selectedPlan,
                      onSubscribe: busy || selectedPlan == null
                          ? null
                          : () => _startAutoRenew(selectedPlan),
                    )
                  else
                    PrepaidPanel(
                      months: _months,
                      minMonths: _minMonths,
                      processor: _processor,
                      busy: busy,
                      unitPrice: unitPrice,
                      totalPrice: _durationValid ? prepaidTotal : null,
                      currency: currency,
                      onMonthsChanged: (m) => setState(() => _months = m),
                      onDurationValidityChanged: (valid) =>
                          setState(() => _durationValid = valid),
                      onProcessorChanged: (p) => setState(() => _processor = p),
                      onContinue: busy || unitPrice == null || !_durationValid
                          ? null
                          : _startPrepaidPurchase,
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
