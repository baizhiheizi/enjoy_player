/// Profile cards (the `Profile` board): the hero card (logo-ring avatar,
/// Literata name, plan chip, Enjoy ID, Edit profile / Upgrade), the Practice
/// card and the Credits today card.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/utils/avatar_url.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/subscription_tier_label.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/shell/profile/profile_credits_card.dart';
export 'package:enjoy_player/shell/profile/profile_practice_card.dart';

const double _kAvatarSize = 92;
const double _kCompactAvatarSize = 64;
const double _kHeroCompactBelow = 600;

final RegExp _digitsOnlyRegExp = RegExp(r'^\d+$');

/// `10482231` → `1048 2231`; non-numeric ids are left alone.
String formatEnjoyId(String id) {
  if (!_digitsOnlyRegExp.hasMatch(id)) return id;
  final groups = <String>[];
  for (var i = 0; i < id.length; i += 4) {
    groups.add(id.substring(i, (i + 4).clamp(0, id.length)));
  }
  return groups.join(' ');
}

class ProfileHeroCard extends ConsumerWidget {
  const ProfileHeroCard({required this.profile, super.key});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tier = ref.watch(currentTierProvider);
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final p = profile;

    Future<void> copyEnjoyId() async {
      await Clipboard.setData(ClipboardData(text: p.id));
      if (context.mounted) {
        AppNotice.success(context, l10n.profileCopied);
      }
    }

    Widget avatar(double size) {
      final ring = size >= _kAvatarSize ? 3.0 : 2.0;
      return Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(ring),
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: t.logo),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: t.paper, width: ring),
          ),
          child: EnjoyAvatar(
            name: p.name,
            imageUrl: rasterAvatarUrl(p.avatarUrl),
            size: size - ring * 4,
          ),
        ),
      );
    }

    Widget identity({required bool compact}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              p.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: enjoyDisplayStyle(
                context,
                size: compact ? 26 : 36,
                color: t.ink,
                height: 1.1,
                letterSpacing: compact ? -0.4 : -0.72,
              ),
            ),
            Container(
              constraints: const BoxConstraints(minHeight: 24),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: ShapeDecoration(
                color: tier == SubscriptionTier.free ? t.sunk : t.brandSoft,
                shape: const StadiumBorder(),
              ),
              child: Text(
                subscriptionTierLabel(l10n, tier),
                style: tt.labelSmall?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tier == SubscriptionTier.free ? t.ink2 : t.brandInk,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 2 : 6),
        Tooltip(
          message: l10n.profileCopyId,
          child: EnjoyPressable(
            key: const ValueKey<String>('profile-copy-enjoy-id'),
            onTap: copyEnjoyId,
            semanticsLabel: l10n.profileCopyId,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: compact ? t.iconButtonSizePhone : 32,
                minWidth: compact ? t.iconButtonSizePhone : 32,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      l10n.profileFieldEnjoyId,
                      style: tt.bodySmall?.copyWith(
                        fontSize: 13,
                        color: t.ink3,
                      ),
                    ),
                    Text(
                      formatEnjoyId(p.id),
                      style: enjoyMonoStyle(context, size: 13, color: t.ink2),
                    ),
                    Icon(EnjoyIcons.copy, size: 14, color: t.ink3),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );

    List<Widget> buttons({required bool expand}) => [
      EnjoyButton.secondary(
        expand: expand,
        onPressed: () => context.push(AppRoutes.profileEdit),
        child: Text(l10n.profileEditEntry),
      ),
      if (tier == SubscriptionTier.free)
        EnjoyButton.brand(
          expand: expand,
          onPressed: () => context.push(kSubscriptionRoutePath),
          child: Text(l10n.subscriptionUpgrade),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _kHeroCompactBelow) {
          return DecoratedBox(
            decoration: ShapeDecoration(
              color: t.paper,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(t.radiusCard),
              ),
              shadows: t.shadowLift,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      avatar(_kCompactAvatarSize),
                      const SizedBox(width: 16),
                      Expanded(child: identity(compact: true)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final (i, button) in buttons(
                        expand: true,
                      ).indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(child: button),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        }
        return DecoratedBox(
          decoration: ShapeDecoration(
            color: t.paper,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusSheet),
            ),
            shadows: t.shadowLift,
          ),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Row(
              children: [
                avatar(_kAvatarSize),
                const SizedBox(width: 22),
                Expanded(child: identity(compact: false)),
                const SizedBox(width: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: buttons(expand: false),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
