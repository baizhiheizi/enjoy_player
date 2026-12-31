/// Shared auth gate for lookup sheet sections.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_section_shimmer.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Marks a lookup subtree whose signed-out CTA is already lifted to the
/// top-level auth banner so individual sections never duplicate brand buttons.
class LookupAuthScope extends InheritedWidget {
  const LookupAuthScope({
    required this.handledByBanner,
    required super.child,
    super.key,
  });

  final bool handledByBanner;

  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<LookupAuthScope>()
          ?.handledByBanner ??
      false;

  @override
  bool updateShouldNotify(LookupAuthScope oldWidget) =>
      handledByBanner != oldWidget.handledByBanner;
}

/// Auth resolution phase for lookup gating.
enum LookupAuthGatePhase { loading, error, signedIn, signedOut }

/// Maps [authCtrlProvider] state into a lookup auth gate phase.
///
/// Treats any terminal error as gated even if a previous [AuthSignedIn]
/// value is still cached on the [AsyncValue].
LookupAuthGatePhase lookupAuthGatePhase(AsyncValue<AuthState> auth) {
  if (auth.isLoading && !auth.isRefreshing) return LookupAuthGatePhase.loading;
  if (auth.hasError) return LookupAuthGatePhase.error;
  return auth.value is AuthSignedIn
      ? LookupAuthGatePhase.signedIn
      : LookupAuthGatePhase.signedOut;
}

/// Guards a lookup section body behind the signed-in check.
///
/// When [LookupAuthScope.of] reports that the parent sheet already mounts
/// [LookupAuthBanner], signed-out sections render quiet helper copy instead
/// of repeating brand sign-in buttons across cards.
class LookupSectionAuthGate extends ConsumerWidget {
  const LookupSectionAuthGate({
    required this.surface,
    required this.child,
    super.key,
  });

  /// Which lookup surface the callout should attribute the sign-in prompt to.
  final AuthRequiredSurface surface;

  /// Rendered only when the user is [AuthSignedIn].
  final Widget child;

  Widget _signedOutFallback(BuildContext context) {
    if (LookupAuthScope.of(context)) {
      final t = EnjoyThemeTokens.of(context);
      final l10n = AppLocalizations.of(context)!;
      return Text(
        l10n.lookupCloudRequiresSignIn,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: t.ink3, height: 1.4),
      );
    }
    return AuthRequiredCallout(surface: surface, compact: true);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = ref.watch(authCtrlProvider.select(lookupAuthGatePhase));
    return switch (phase) {
      LookupAuthGatePhase.loading => const LookupSectionShimmer(),
      LookupAuthGatePhase.signedIn => child,
      LookupAuthGatePhase.error => _signedOutFallback(context),
      LookupAuthGatePhase.signedOut => _signedOutFallback(context),
    };
  }
}
