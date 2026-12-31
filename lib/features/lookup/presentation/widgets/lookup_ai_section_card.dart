/// Shared shell for the lookup sheet sections.
///
/// Every lookup section renders the same scaffold: an expandable tonal card
/// whose body is gated behind the signed-in check. The body is built only
/// after the gate lets it through, so a signed-out reader never triggers the
/// section's provider — and therefore never spends a credit.
library;

import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/lookup/application/lookup_credits_exhausted_provider.dart';
import 'package:enjoy_player/features/lookup/presentation/lookup_credits_reporting.dart';
import 'package:enjoy_player/features/lookup/presentation/lookup_section_error_widget.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_expansion_card.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_refresh_icon_button.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_section_auth_gate.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_section_shimmer.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:material_ui/material_ui.dart';

/// The expandable card plus auth gate every lookup sheet section renders.
class LookupSectionShell extends StatelessWidget {
  const LookupSectionShell({
    required this.title,
    required this.initiallyExpanded,
    required this.surface,
    required this.bodyBuilder,
    this.leading,
    this.headerTrailingBuilder,
    super.key,
  });

  final String title;
  final bool initiallyExpanded;
  final Widget? leading;
  final AuthRequiredSurface surface;
  final WidgetBuilder? headerTrailingBuilder;

  /// Built inside the auth gate, so it runs only for a signed-in reader.
  final Widget Function(BuildContext context) bodyBuilder;

  @override
  Widget build(BuildContext context) {
    return LookupExpansionCard(
      title: title,
      initiallyExpanded: initiallyExpanded,
      leading: leading,
      headerTrailingBuilder: headerTrailingBuilder,
      bodyBuilder: (_) => LookupSectionAuthGate(
        surface: surface,
        child: Builder(builder: bodyBuilder),
      ),
    );
  }
}

/// A lookup sheet section whose body comes from a provider-backed value.
///
/// Owns the whole async shell — the auth gate, header refresh control, loading
/// shimmer, shared error surface, and credits bookkeeping — so a section only
/// describes its own body.
class LookupAiSectionCard<T> extends ConsumerWidget {
  const LookupAiSectionCard({
    required this.title,
    required this.initiallyExpanded,
    required this.leading,
    required this.surface,
    required this.section,
    required this.provider,
    required this.onRetry,
    required this.bodyBuilder,
    this.peekInitialData,
    super.key,
  });

  final String title;
  final bool initiallyExpanded;
  final Widget leading;
  final AuthRequiredSurface surface;
  final LookupSectionId section;

  /// Watched inside the auth gate, never while signed out.
  final ProviderListenable<AsyncValue<T>> provider;

  /// Re-attempts the section's fetch.
  final VoidCallback onRetry;

  final T? Function()? peekInitialData;

  final Widget Function(BuildContext context, T data, AsyncValue<T> value)
  bodyBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return LookupSectionShell(
      title: title,
      initiallyExpanded: initiallyExpanded,
      leading: leading,
      surface: surface,
      headerTrailingBuilder: (_) => Consumer(
        builder: (context, ref, _) {
          final authPhase = ref.watch(
            authCtrlProvider.select(lookupAuthGatePhase),
          );
          if (authPhase != LookupAuthGatePhase.signedIn) {
            return const SizedBox.shrink();
          }
          final async = ref.watch(provider);
          final hasData =
              async.hasValue ||
              (async.isLoading && peekInitialData?.call() != null);
          if (!hasData) return const SizedBox.shrink();
          return LookupRefreshIconButton(
            key: ObjectKey(async),
            l10n: l10n,
            isRetrying: async.isRefreshing,
            onRetry: onRetry,
          );
        },
      ),
      bodyBuilder: (_) => Consumer(
        builder: (context, ref, _) {
          final async = ref.watch(provider);
          return async.when(
            skipLoadingOnReload: true,
            data: (T data) {
              scheduleLookupCreditsClear(
                context,
                ref,
                section,
                resultToken: data,
              );
              return bodyBuilder(context, data, async);
            },
            loading: () {
              final hit = peekInitialData?.call();
              if (hit != null) {
                scheduleLookupCreditsClear(
                  context,
                  ref,
                  section,
                  resultToken: hit,
                );
                return bodyBuilder(context, hit, async);
              }
              return const LookupSectionShimmer();
            },
            error: (Object e, StackTrace st) => lookupSectionErrorWidget(
              context: context,
              ref: ref,
              l10n: l10n,
              section: section,
              surface: surface,
              error: e,
              onRetry: onRetry,
              isRetrying: async.hasError && async.isLoading,
            ),
          );
        },
      ),
    );
  }
}
