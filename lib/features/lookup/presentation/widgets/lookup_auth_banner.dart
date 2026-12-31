/// Single sheet-level signed-out banner for the lookup sheet.
library;

import 'dart:async';

import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_section_auth_gate.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/features/lookup/presentation/widgets/lookup_section_auth_gate.dart'
    show LookupAuthScope;

/// Top-level sign-in banner shown once in the lookup sheet while signed out.
class LookupAuthBanner extends ConsumerWidget {
  const LookupAuthBanner({this.bottomSpace = 12, super.key});

  final double bottomSpace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = ref.watch(authCtrlProvider.select(lookupAuthGatePhase));
    if (phase == LookupAuthGatePhase.signedIn ||
        phase == LookupAuthGatePhase.loading) {
      return const SizedBox.shrink();
    }

    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;
    final (title, body) = AuthRequiredSurface.lookupTranslation.messages(l10n);

    return Padding(
      key: const ValueKey('lookup-auth-banner'),
      padding: EdgeInsets.only(bottom: bottomSpace),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: t.sunk,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusTile),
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
                  Icon(EnjoyIcons.lockPerson, color: t.brandInk, size: 20),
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
                size: EnjoyButtonSize.small,
                onPressed: () {
                  unawaited(
                    context.push(
                      AppRoutes.signInWithRawFrom(
                        AuthRequiredSurface.lookupTranslation.fromQueryParam,
                      ),
                    ),
                  );
                },
                child: Text(l10n.syncScreenGoSignIn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
