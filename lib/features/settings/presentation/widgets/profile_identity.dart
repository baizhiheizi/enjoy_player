/// Shared profile identity primitives for the Settings surfaces.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:material_ui/material_ui.dart';

/// Logo-ring avatar shared by the account surfaces (settings pane, hub card).
class AccountAvatar extends StatelessWidget {
  const AccountAvatar({super.key, required this.name, this.avatarUrl});

  final String name;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return EnjoyAvatar(name: name, imageUrl: avatarUrl, size: 46, ring: true);
  }
}

/// Signed-in identity row: logo-ring avatar, name over a secondary line, and
/// an optional trailing affordance (tier chip, chevron).
class SettingsProfileIdentityRow extends StatelessWidget {
  const SettingsProfileIdentityRow({
    super.key,
    required this.name,
    required this.secondaryText,
    this.avatarUrl,
    this.trailing,
  });

  final String name;
  final String secondaryText;
  final String? avatarUrl;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return Row(
      children: [
        AccountAvatar(name: name, avatarUrl: avatarUrl),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: t.ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                secondaryText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink3),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}
