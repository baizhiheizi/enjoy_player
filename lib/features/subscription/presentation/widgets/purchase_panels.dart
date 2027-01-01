/// Per-path call-to-action blocks beneath the unified modal's path selector.
library;

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/subscription/domain/payment_processor.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_plan.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/payment_processor_option.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/purchase_amount_format.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/subscription_duration_selector.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Auto-renew call to action: provider caption plus the subscribe button.
/// Stays disabled while [busy], while [blocked] by an existing active
/// auto-renew, or while [plan] has not resolved.
class AutoRenewPanel extends StatelessWidget {
  const AutoRenewPanel({
    required this.busy,
    required this.blocked,
    required this.plan,
    required this.onSubscribe,
    super.key,
  });

  final bool busy;
  final bool blocked;
  final SubscriptionPlan? plan;
  final VoidCallback? onSubscribe;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final disabled = busy || blocked || plan == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          key: const ValueKey('auto-renew-provider-callout'),
          decoration: ShapeDecoration(
            color: t.sunk,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusControl),
              side: BorderSide(color: t.line),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(t.space12),
            child: Text(
              l10n.subscriptionAutoRenewProvider('Stripe'),
              style: tt.bodySmall?.copyWith(color: t.ink2),
            ),
          ),
        ),
        SizedBox(height: t.space12),
        EnjoyButton.brand(
          onPressed: disabled ? null : onSubscribe,
          child: busy
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const LoadingIcon(size: 18),
                    SizedBox(width: t.space12),
                    Text(l10n.subscriptionRedirectingToPayment),
                  ],
                )
              : Text(l10n.subscriptionPurchaseModalSubscribeAutoRenewCta),
        ),
      ],
    );
  }
}

/// Pay-once call to action: duration and processor pickers, the computed
/// total, and the continue button.
class PrepaidPanel extends StatelessWidget {
  const PrepaidPanel({
    required this.months,
    required this.processor,
    required this.busy,
    required this.unitPrice,
    required this.totalPrice,
    required this.onMonthsChanged,
    required this.onProcessorChanged,
    required this.onContinue,
    this.onDurationValidityChanged,
    this.minMonths = kSubscriptionMinCustomMonths,
    this.currency = 'USD',
    super.key,
  });

  final int months;
  final int minMonths;
  final PaymentProcessor processor;
  final bool busy;
  final double? unitPrice;
  final double? totalPrice;
  final String currency;
  final ValueChanged<int> onMonthsChanged;
  final ValueChanged<bool>? onDurationValidityChanged;
  final ValueChanged<PaymentProcessor> onProcessorChanged;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final total = totalPrice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SubscriptionDurationSelector(
          months: months,
          minMonths: minMonths,
          enabled: !busy,
          onMonthsChanged: onMonthsChanged,
          onValidityChanged: onDurationValidityChanged,
        ),
        SizedBox(height: t.space16),
        Text(
          l10n.subscriptionPurchasePaymentMethod,
          style: tt.titleSmall?.copyWith(color: t.ink),
        ),
        SizedBox(height: t.space8),
        PaymentProcessorOption(
          processor: PaymentProcessor.stripe,
          selected: processor == PaymentProcessor.stripe,
          enabled: !busy,
          onSelected: () => onProcessorChanged(PaymentProcessor.stripe),
        ),
        SizedBox(height: t.space8),
        PaymentProcessorOption(
          processor: PaymentProcessor.mixin,
          selected: processor == PaymentProcessor.mixin,
          enabled: !busy,
          onSelected: () => onProcessorChanged(PaymentProcessor.mixin),
        ),
        SizedBox(height: t.space12),
        DecoratedBox(
          key: const ValueKey('prepaid-total-summary'),
          decoration: ShapeDecoration(
            color: t.sunk,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusControl),
              side: BorderSide(color: t.line),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(t.space16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    l10n.subscriptionTotalPriceLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodyMedium?.copyWith(color: t.ink2),
                  ),
                ),
                SizedBox(width: t.space12),
                Flexible(
                  child: Text(
                    l10n.subscriptionTotalPrice(
                      total != null
                          ? formatCurrencyAmount(
                              total,
                              currency: currency,
                              locale: locale,
                            )
                          : '—',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: t.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: t.space16),
        EnjoyButton.brand(
          onPressed: onContinue,
          child: busy
              ? const LoadingIcon(size: 20)
              : Text(l10n.subscriptionContinueToPayment),
        ),
      ],
    );
  }
}
