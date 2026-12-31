/// Reusable “sign in to use this feature” UI for Enjoy account–gated flows.
library;

import 'dart:async';

import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/empty_state.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Where the user was when auth was required (appended to `/sign-in?from=`).
enum AuthRequiredSurface {
  lookupTranslation,
  lookupDictionary,
  lookupContextual,
  cloud,
  sync,
  credits,
  subscription,
  profile,
  profileEdit,
  profilePreferences,
  pronunciationCheckup,
}

extension AuthRequiredSurfaceX on AuthRequiredSurface {
  String get fromQueryParam => switch (this) {
    AuthRequiredSurface.lookupTranslation => 'lookup_translation',
    AuthRequiredSurface.lookupDictionary => 'lookup_dictionary',
    AuthRequiredSurface.lookupContextual => 'lookup_contextual',
    AuthRequiredSurface.cloud => 'cloud',
    AuthRequiredSurface.sync => 'sync',
    AuthRequiredSurface.credits => 'credits',
    AuthRequiredSurface.subscription => 'subscription',
    AuthRequiredSurface.profile => 'profile',
    AuthRequiredSurface.profileEdit => 'profile_edit',
    AuthRequiredSurface.profilePreferences => 'profile_preferences',
    AuthRequiredSurface.pronunciationCheckup => kPronunciationRoutePath,
  };

  /// Title + body for the callout (localized).
  (String title, String body) messages(AppLocalizations l10n) => switch (this) {
    AuthRequiredSurface.lookupTranslation ||
    AuthRequiredSurface.lookupDictionary ||
    AuthRequiredSurface.lookupContextual => (
      l10n.authRequiredCloudFeaturesTitle,
      l10n.lookupCloudRequiresSignIn,
    ),
    AuthRequiredSurface.cloud => (
      l10n.cloudScreenTitle,
      l10n.cloudSignedOutBody,
    ),
    AuthRequiredSurface.sync => (
      l10n.syncScreenTitle,
      l10n.syncScreenSignedOutBody,
    ),
    AuthRequiredSurface.credits => (
      l10n.creditsUsageTitle,
      l10n.authRequiredCreditsBody,
    ),
    AuthRequiredSurface.subscription => (
      l10n.subscriptionTitle,
      l10n.authRequiredSubscriptionBody,
    ),
    AuthRequiredSurface.profile => (
      l10n.authSignInTitle,
      l10n.authRequiredProfileBody,
    ),
    AuthRequiredSurface.profileEdit => (
      l10n.profileEditTitle,
      l10n.authRequiredProfileBody,
    ),
    AuthRequiredSurface.profilePreferences => (
      l10n.profileSectionPreferences,
      l10n.authRequiredProfileBody,
    ),
    AuthRequiredSurface.pronunciationCheckup => (
      l10n.speechDnaTitle,
      l10n.authRequiredPronunciationBody,
    ),
  };
}

/// Shows a sign-in CTA when the user is not [AuthSignedIn].
///
/// [compact] fits lookup sheet sections; full layout uses [EmptyState].
class AuthRequiredCallout extends ConsumerWidget {
  const AuthRequiredCallout({
    required this.surface,
    this.compact = false,
    super.key,
  });

  final AuthRequiredSurface surface;
  final bool compact;

  void _openSignIn(BuildContext context) {
    unawaited(
      context.push(AppRoutes.signInWithRawFrom(surface.fromQueryParam)),
    );
  }

  Widget _buildPlaceholder(BuildContext context, AppLocalizations l10n) {
    final (title, body) = surface.messages(l10n);
    if (compact) {
      return _CompactCallout(
        title: title,
        body: body,
        buttonLabel: l10n.syncScreenGoSignIn,
        onSignIn: () => _openSignIn(context),
      );
    }
    return EmptyState(
      title: title,
      subtitle: body,
      action: () => _openSignIn(context),
      actionLabel: l10n.syncScreenGoSignIn,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final auth = ref.watch(authCtrlProvider);

    return auth.when(
      data: (state) {
        if (state is AuthSignedIn) {
          return const SizedBox.shrink();
        }
        return _buildPlaceholder(context, l10n);
      },
      loading: () => compact
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: SkeletonTickerHost(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Skeleton.line(width: double.infinity),
                    const SizedBox(height: 8),
                    Skeleton.line(width: double.infinity, height: 12),
                    const SizedBox(height: 8),
                    Skeleton.line(width: 140, height: 12),
                  ],
                ),
              ),
            )
          : const SkeletonMediaList(),
      error: (_, _) => _buildPlaceholder(context, l10n),
    );
  }
}

class _CompactCallout extends StatelessWidget {
  const _CompactCallout({
    required this.title,
    required this.body,
    required this.buttonLabel,
    required this.onSignIn,
  });

  final String title;
  final String body;
  final String buttonLabel;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusCard),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(t.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(EnjoyIcons.lockPerson, color: t.brandInk, size: 22),
                SizedBox(width: t.space8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        title,
                        style: tt.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      SizedBox(height: t.space4),
                      Text(
                        body,
                        style: tt.bodySmall?.copyWith(
                          color: t.ink2,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: t.space12),
            EnjoyButton.brand(
              icon: EnjoyIcons.signIn,
              onPressed: onSignIn,
              child: Text(buttonLabel),
            ),
          ],
        ),
      ),
    );
  }
}
