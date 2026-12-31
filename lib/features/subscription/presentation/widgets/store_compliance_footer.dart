/// App Store and Google Play compliance footer: restore, manage, disclosure,
/// and legal links.
library;

import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/utils/launch_pay_url.dart';
import 'package:enjoy_player/domain/app_links.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class StoreComplianceFooter extends ConsumerWidget {
  const StoreComplianceFooter({super.key});

  String get _manageUrl => defaultTargetPlatform == TargetPlatform.android
      ? kGooglePlayManageSubscriptionsUrl
      : kAppleManageSubscriptionsUrl;

  Future<void> _launchExternal(BuildContext context, String url) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await launchPayUrl(url);
    } catch (e) {
      if (!context.mounted) return;
      showPurchaseErrorNotice(
        context,
        e,
        l10n,
        fallback: l10n.subscriptionPaymentLaunchFailed,
      );
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await ref.read(storeIapCtrlProvider.notifier).restorePurchases();
    } catch (e) {
      if (!context.mounted) return;
      showPurchaseErrorNotice(
        context,
        e,
        l10n,
        fallback: l10n.subscriptionPurchaseFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final busy = ref.watch(storeIapCtrlProvider.select((s) => s.busy));

    return EnjoyCard(
      padding: EdgeInsets.all(t.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: t.space12,
            runSpacing: t.space8,
            alignment: WrapAlignment.start,
            children: [
              EnjoyButton.secondary(
                size: EnjoyButtonSize.small,
                onPressed: busy
                    ? null
                    : () => unawaited(_restore(context, ref)),
                child: Text(l10n.subscriptionRestorePurchases),
              ),
              EnjoyButton.ghost(
                size: EnjoyButtonSize.small,
                onPressed: () =>
                    unawaited(_launchExternal(context, _manageUrl)),
                child: Text(l10n.subscriptionManageSubscription),
              ),
            ],
          ),
          SizedBox(height: t.space12),
          Text(
            l10n.subscriptionStoreAutoRenewDisclosure,
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          SizedBox(height: t.space8),
          Wrap(
            spacing: t.space12,
            runSpacing: t.space4,
            children: [
              EnjoyButton.ghost(
                size: EnjoyButtonSize.small,
                onPressed: () =>
                    unawaited(_launchExternal(context, kEnjoyPrivacyPolicyUrl)),
                child: Text(l10n.subscriptionPrivacyPolicy),
              ),
              EnjoyButton.ghost(
                size: EnjoyButtonSize.small,
                onPressed: () => unawaited(
                  _launchExternal(context, kEnjoyTermsOfServiceUrl),
                ),
                child: Text(l10n.subscriptionTermsOfUse),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class StoreStripeConflictBanner extends StatelessWidget {
  const StoreStripeConflictBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return DecoratedBox(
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
          l10n.subscriptionStoreConflictStripeActive,
          style: tt.bodySmall?.copyWith(color: t.ink2),
        ),
      ),
    );
  }
}
