/// Editorial sign-in screen — native provider hub and OTP flow.
library;

import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_platform_support.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/email_otp_sign_in_flow.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/sign_in_flow_scaffold.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SignInScreen extends ConsumerWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final auth = ref.watch(authCtrlProvider);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return SignInFlowScaffold(
      child: auth.when(
        data: (state) {
          if (state is AuthSignedIn) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(t.space32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      EnjoyIcons.checkCircleFill,
                      size: 72,
                      color: cs.primary,
                    ),
                    SizedBox(height: t.space24),
                    Text(
                      l10n.authSignedInSuccess,
                      textAlign: TextAlign.center,
                      style: tt.headlineSmall,
                    ),
                  ],
                ),
              ),
            );
          }
          if (state is AuthAwaitingOtp) {
            return OtpResumePane(otp: state);
          }
          if (state is AuthSigningInWebPkce) {
            return _WebPkceWaitingPane();
          }
          return const _SignInHub();
        },
        loading: () => const Center(child: SkeletonAppBootstrap()),
        error: (e, _) => Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
            child: Padding(
              padding: EdgeInsets.all(t.space24),
              child: ErrorState(
                message: l10n.errorNetwork,
                onRetry: () => ref.invalidate(authCtrlProvider),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignInHub extends ConsumerWidget {
  const _SignInHub();

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() action,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await action();
    } on AuthFailure catch (e) {
      if (!context.mounted) return;
      AppNotice.error(
        context,
        e.message.isNotEmpty ? e.message : l10n.errorGenericLoadFailed,
      );
    } on Object {
      if (!context.mounted) return;
      AppNotice.error(context, l10n.errorGenericLoadFailed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final notifier = ref.read(authCtrlProvider.notifier);
    final showBrandPanel =
        MediaQuery.sizeOf(context).width >= kSignInBrandPanelMinWidth;

    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: t.space32,
              vertical: t.space40,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!showBrandPanel) ...[
                  Container(
                    key: const ValueKey<String>('sign-in-hub-logo'),
                    width: 72,
                    height: 72,
                    decoration: ShapeDecoration(
                      color: t.paper,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(t.radiusXl),
                        side: BorderSide(color: t.line),
                      ),
                      shadows: t.shadowLift,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SvgPicture.asset(
                        'assets/logo-light.svg',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  SizedBox(height: t.space32),
                ],
                Text(
                  l10n.authSignInTitle,
                  textAlign: TextAlign.center,
                  style: enjoyDisplayStyle(
                    context,
                    size: 40,
                    color: cs.onSurface,
                  ),
                ),
                SizedBox(height: t.space12),
                Text(
                  l10n.authSignInSubtitle,
                  textAlign: TextAlign.center,
                  style: tt.bodyLarge?.copyWith(
                    color: cs.onSurfaceVariant,
                    height: 1.55,
                  ),
                ),
                SizedBox(height: t.space32),
                if (nativeGoogleSignInSupported) ...[
                  EnjoyButton.secondary(
                    size: EnjoyButtonSize.large,
                    expand: true,
                    icon: EnjoyIcons.google,
                    onPressed: () =>
                        _run(context, ref, notifier.signInWithGoogle),
                    child: Text(l10n.authContinueWithGoogle),
                  ),
                  SizedBox(height: t.space12 - 2),
                ],
                if (nativeAppleSignInSupported) ...[
                  EnjoyButton.secondary(
                    size: EnjoyButtonSize.large,
                    expand: true,
                    icon: EnjoyIcons.apple,
                    onPressed: () =>
                        _run(context, ref, notifier.signInWithApple),
                    child: Text(l10n.authContinueWithApple),
                  ),
                  SizedBox(height: t.space12 - 2),
                ],
                EnjoyButton.brand(
                  size: EnjoyButtonSize.large,
                  expand: true,
                  icon: EnjoyIcons.mail,
                  onPressed: () {
                    final from = GoRouterState.of(context)
                        .uri
                        .queryParameters['from'];
                    unawaited(
                      context.push(AppRoutes.signInEmailWithFrom(from)),
                    );
                  },
                  child: Text(l10n.authContinueWithEmail),
                ),
                SizedBox(height: t.space24),
                Row(
                  children: [
                    Expanded(child: Divider(color: t.line)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: t.space12),
                      child: Text(
                        l10n.authOrDivider,
                        style: tt.labelMedium?.copyWith(color: t.ink3),
                      ),
                    ),
                    Expanded(child: Divider(color: t.line)),
                  ],
                ),
                SizedBox(height: t.space12),
                EnjoyButton.ghost(
                  key: const ValueKey<String>('sign-in-other-options'),
                  expand: true,
                  onPressed: () =>
                      _run(context, ref, notifier.startWebPkceSignIn),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          l10n.authOtherSignInOptions,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: t.space4),
                      const Icon(EnjoyIcons.chevronRightDirectional, size: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EmailEntryScreen extends ConsumerWidget {
  const EmailEntryScreen({super.key});

  void _handleBack(BuildContext context, WidgetRef ref) {
    ref.read(authCtrlProvider.notifier).cancelSignIn();
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    final from = router == null
        ? null
        : GoRouterState.of(context).uri.queryParameters['from'];
    router?.go(AppRoutes.signInWithRawFrom(from));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SignInFlowScaffold(
      onBack: () => _handleBack(context, ref),
      child: const EmailOtpSignInFlow(),
    );
  }
}

class _WebPkceWaitingPane extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(t.space32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LoadingIcon(size: 28, strokeWidth: 2.5),
            SizedBox(height: t.space24),
            Text(
              l10n.authWebSignInWaiting,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            SizedBox(height: t.space16),
            EnjoyButton.ghost(
              onPressed: () =>
                  ref.read(authCtrlProvider.notifier).cancelSignIn(),
              child: Text(l10n.authCancel),
            ),
          ],
        ),
      ),
    );
  }
}
