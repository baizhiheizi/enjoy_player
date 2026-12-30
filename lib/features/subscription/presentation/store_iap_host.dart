/// Global observer host for StoreKit 2 and Google Play purchase updates.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/format/cached_number_format.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/features/subscription/application/membership_actions.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class StoreIapHost extends ConsumerStatefulWidget {
  const StoreIapHost({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<StoreIapHost> createState() => _StoreIapHostState();
}

class _StoreIapHostState extends ConsumerState<StoreIapHost> {
  int? _lastNoticeId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!MembershipActions.current().storeIap) return;
      unawaited(ref.read(storeIapCtrlProvider.notifier).ensureStarted());
    });
  }

  void _showNotice(StoreIapNotice notice) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    switch (notice.kind) {
      case StoreIapNoticeKind.subscriptionActivated:
        AppNotice.success(context, l10n.subscriptionStorePurchaseSuccess);
      case StoreIapNoticeKind.creditsGranted:
        final credits = notice.creditsGranted;
        if (credits != null && credits > 0) {
          final formatted = cachedDecimalPattern(
            Localizations.localeOf(context).toString(),
          ).format(credits);
          AppNotice.success(
            context,
            l10n.creditsPackageStoreGranted(formatted),
          );
        } else {
          AppNotice.success(context, l10n.creditsPackagePurchaseSuccess);
        }
      case StoreIapNoticeKind.verificationPending:
        AppNotice.info(context, l10n.subscriptionVerifyTimeout);
      case StoreIapNoticeKind.restored:
        AppNotice.success(context, l10n.subscriptionRestorePurchasesSuccess);
      case StoreIapNoticeKind.restoreEmpty:
        AppNotice.info(context, l10n.subscriptionRestorePurchasesEmpty);
      case StoreIapNoticeKind.stripeConflict:
        final msg = notice.message;
        AppNotice.error(
          context,
          msg != null && msg.isNotEmpty && msg != 'stripe_active'
              ? msg
              : l10n.subscriptionStoreConflictStripeActive,
        );
      case StoreIapNoticeKind.error:
        final msg = notice.message;
        AppNotice.error(
          context,
          msg != null && msg.isNotEmpty ? msg : l10n.subscriptionPurchaseFailed,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!MembershipActions.current().storeIap) {
      return widget.child;
    }

    ref.listen<AsyncValue<AuthState>>(authCtrlProvider, (prev, next) {
      if (next.value is AuthSignedIn) {
        unawaited(ref.read(storeIapCtrlProvider.notifier).ensureStarted());
      }
    });

    ref.listen<StoreIapState>(storeIapCtrlProvider, (prev, next) {
      final notice = next.notice;
      if (notice == null || notice.id == _lastNoticeId) return;
      _lastNoticeId = notice.id;
      _showNotice(notice);
    });

    return widget.child;
  }
}
