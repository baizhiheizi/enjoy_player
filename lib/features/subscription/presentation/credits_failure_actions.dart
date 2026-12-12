/// Surfaces [CreditsFailure] with navigation to subscription management.
///
/// The single presentation seam for credits-exhausted rejections across all
/// AI surfaces (spec 045): a shared localized message builder (with credit
/// numbers when the worker envelope was parsed), the unified CTA label, the
/// CTA button, and the snackbar helper. Inline idioms reuse
/// [creditsFailureMessage] and [CreditsCtaButton] so every surface shows the
/// same message and the same destination.
library;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Builds the user-facing message for [failure].
///
/// When the worker envelope was parsed (`required` + `used`/`limit`), the
/// message spells out the numbers ("This action needs 750 credits, but only
/// 200 are left today."), optionally with the reset time. Otherwise it falls
/// back to the generic `subscriptionCreditsLimitMessageWithPackages` copy.
/// Never returns [CreditsFailure.message] — that is the raw internal string
/// (e.g. `HTTP 402`).
String creditsFailureMessage(CreditsFailure failure, AppLocalizations l10n) {
  final required = failure.requiredCredits;
  final remaining = failure.remainingCredits;

  if (required != null && remaining != null && remaining >= 0) {
    final body = l10n.creditsExhaustedDetailed(required, remaining);
    final resetAt = failure.resetAt;
    if (resetAt != null) {
      final time = cachedDateFormat(
        'jm MEd',
        l10n.localeName,
      ).format(resetAt.toLocal());
      return '$body ${l10n.creditsExhaustedResets(time)}';
    }
    return body;
  }

  return l10n.subscriptionCreditsLimitMessageWithPackages;
}

/// Unified CTA label for every credits-error surface (spec 045 FR-003).
String creditsCtaLabel(AppLocalizations l10n) =>
    l10n.subscriptionViewPlansAndPackages;

/// The button treatment a credits CTA takes in its host surface.
enum CreditsCtaStyle {
  /// Inline text button, beside an error message.
  text,

  /// Brand button — the one primary action of a callout.
  brand,

  /// Ghost button — the low-emphasis action of a failure card.
  ghost,
}

/// The credits CTA button: the unified label and the `/subscription`
/// destination in one widget, so every credits surface offers the same
/// one-tap recovery path (spec 045 FR-003).
class CreditsCtaButton extends StatelessWidget {
  const CreditsCtaButton({super.key, this.style = CreditsCtaStyle.text});

  /// The treatment to render; defaults to the inline text button.
  final CreditsCtaStyle style;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = Text(creditsCtaLabel(l10n));
    return switch (style) {
      CreditsCtaStyle.text => TextButton(
        onPressed: () => context.push(kSubscriptionRoutePath),
        child: label,
      ),
      CreditsCtaStyle.brand => EnjoyButton.brand(
        size: EnjoyButtonSize.small,
        onPressed: () => context.push(kSubscriptionRoutePath),
        child: label,
      ),
      CreditsCtaStyle.ghost => EnjoyButton.ghost(
        onPressed: () => context.push(kSubscriptionRoutePath),
        child: label,
      ),
    };
  }
}

/// The credits CTA as a notice action — the label and the destination in one
/// record, for surfaces that report the failure as an [AppNotice] toast.
///
/// [router] is captured by the caller so the action stays safe to press after
/// the originating widget is gone.
AppNoticeAction creditsCtaAction(GoRouter router, AppLocalizations l10n) => (
  label: creditsCtaLabel(l10n),
  onPressed: () => router.push(kSubscriptionRoutePath),
);

/// Shows the credits error as an [AppNotice.error] snackbar with the
/// one-tap CTA to the subscription screen (plans + credits packages).
void showCreditsFailureNotice(BuildContext context, CreditsFailure failure) {
  final l10n = AppLocalizations.of(context)!;
  final router = GoRouter.of(context);
  AppNotice.error(
    context,
    creditsFailureMessage(failure, l10n),
    action: (
      label: creditsCtaLabel(l10n),
      onPressed: () => router.push(kSubscriptionRoutePath),
    ),
  );
}

/// Maps [error] from a subscription or credits checkout/cancel flow to a
/// localized user-facing message.
///
/// Handles typed [StateError] sentinels from `launchPayUrl`
/// (`'missing_pay_url'`, `'invalid_pay_url'`, `'launch_failed'`),
/// [CreditsFailure] via [creditsFailureMessage], [SubscriptionConflictFailure]
/// when [conflictFallback] is supplied, non-empty [AppFailure.message], and
/// [fallback] otherwise.
String purchaseErrorMessage(
  Object error,
  AppLocalizations l10n, {
  required String fallback,
  String? conflictFallback,
}) {
  return switch (error) {
    StateError(:final message)
        when message == 'missing_pay_url' || message == 'invalid_pay_url' =>
      l10n.subscriptionPaymentUrlMissing,
    StateError(:final message) when message == 'launch_failed' =>
      l10n.subscriptionPaymentLaunchFailed,
    final CreditsFailure f => creditsFailureMessage(f, l10n),
    SubscriptionConflictFailure(:final message) when conflictFallback != null =>
      message.isNotEmpty && message != 'stripe_active'
          ? message
          : conflictFallback,
    SubscriptionConflictFailure(:final message)
        when message == 'stripe_active' =>
      l10n.subscriptionStoreConflictStripeActive,
    AppFailure(:final message) => message.isNotEmpty ? message : fallback,
    _ => fallback,
  };
}

/// Shows an [AppNotice.error] snackbar for [error] using [purchaseErrorMessage].
void showPurchaseErrorNotice(
  BuildContext context,
  Object error,
  AppLocalizations l10n, {
  required String fallback,
  String? conflictFallback,
}) {
  AppNotice.error(
    context,
    purchaseErrorMessage(
      error,
      l10n,
      fallback: fallback,
      conflictFallback: conflictFallback,
    ),
  );
}
