/// Shared inline failure surface for Craft.
library;

import 'dart:async';

import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/craft_failure_l10n.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Whether [failure] is a technical fault rather than a recoverable product
/// or account state (credits, Pro gate, sign-in).
bool isCraftFaultFailure(CraftFailure failure) {
  if (failure is CraftCreditsFailure || failure is CraftProRequiredFailure) {
    return false;
  }
  return failure.action == CraftFailureAction.retry;
}

/// Surface decoration for inline Craft failure boxes: calm neutral `sunk` +
/// `line` for recoverable business states, `errorContainer` strictly for faults.
ShapeDecoration craftFailureSurfaceDecoration(
  BuildContext context,
  CraftFailure failure, {
  double? radius,
}) {
  final t = EnjoyThemeTokens.of(context);
  final isFault = isCraftFaultFailure(failure);
  return ShapeDecoration(
    color: isFault ? Theme.of(context).colorScheme.errorContainer : t.sunk,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius ?? t.radiusControl),
      side: isFault ? BorderSide.none : BorderSide(color: t.line),
    ),
  );
}

/// Non-blocking failure caption plus its action.
class CraftInlineFailure extends StatelessWidget {
  const CraftInlineFailure({
    required this.failure,
    required this.l10n,
    super.key,
  });

  final CraftFailure failure;
  final AppLocalizations l10n;

  ({String label, VoidCallback onPressed})? _action(BuildContext context) {
    if (failure is CraftCreditsFailure) {
      return (
        label: creditsCtaLabel(l10n),
        onPressed: () => unawaited(context.push(kSubscriptionRoutePath)),
      );
    }
    if (failure is CraftProRequiredFailure) {
      return (
        label: l10n.subscriptionUpgradeShort,
        onPressed: () => unawaited(context.push(kSubscriptionRoutePath)),
      );
    }
    switch (failure.action) {
      case CraftFailureAction.signIn:
        return (
          label: l10n.craftSignInCta,
          onPressed: () => unawaited(context.push('/sign-in')),
        );
      case CraftFailureAction.retry:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final theme = Theme.of(context);
    final action = _action(context);
    final isFault = isCraftFaultFailure(failure);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          failure.message(l10n),
          style: theme.textTheme.bodySmall?.copyWith(
            color: isFault ? t.danger : t.ink2,
            height: 1.4,
          ),
        ),
        if (action != null) ...[
          SizedBox(height: t.space4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: EnjoyButton.ghost(
              size: EnjoyButtonSize.small,
              onPressed: action.onPressed,
              child: Text(action.label),
            ),
          ),
        ],
      ],
    );
  }
}
