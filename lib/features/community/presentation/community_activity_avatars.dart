/// Avatar rendering for the community activity card: overlapping stack.
library;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/utils/local_thumbnail.dart';
import 'package:enjoy_player/features/community/domain/active_user.dart';
import 'package:material_ui/material_ui.dart';

const int kMaxAvatarsSummary = 4;
const double kSummaryAvatarSize = 28;
const double kSummaryAvatarOverlap = 7;

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({required this.user, required this.size});

  final ActiveUser user;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = user.avatarUrl;

    Widget fallback() {
      return EnjoyAvatar(name: user.name, size: size);
    }

    if (url == null || url.isEmpty) {
      return fallback();
    }

    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        memCacheWidth: thumbnailCacheWidthFor(size),
        errorWidget: (context, url, error) => fallback(),
      ),
    );
  }
}

class _AvatarBorder extends StatelessWidget {
  const _AvatarBorder({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: EnjoyThemeTokens.of(context).paper, width: 2),
      ),
      child: child,
    );
  }
}

/// Internal building block for `CommunityActivityCard`; not public API.
class OverlappingAvatarStack extends StatelessWidget {
  const OverlappingAvatarStack({
    super.key,
    required this.users,
    required this.totalCount,
    required this.maxShown,
    required this.cs,
  });

  final List<ActiveUser> users;
  final int totalCount;
  final int maxShown;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final shown = users.take(maxShown).toList();
    final extra = totalCount > maxShown ? totalCount - maxShown : 0;
    final slots = shown.length + (extra > 0 ? 1 : 0);
    if (slots == 0) return const SizedBox.shrink();

    const step = kSummaryAvatarSize - kSummaryAvatarOverlap;
    final width = kSummaryAvatarSize + (slots - 1) * step;
    final overflowLabel = extra > 99 ? '+99' : '+$extra';

    return SizedBox(
      width: width,
      height: kSummaryAvatarSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < shown.length; i++)
            PositionedDirectional(
              start: i * step,
              child: _AvatarBorder(
                child: _UserAvatar(user: shown[i], size: kSummaryAvatarSize),
              ),
            ),
          if (extra > 0)
            PositionedDirectional(
              start: shown.length * step,
              child: _AvatarBorder(
                child: Container(
                  width: kSummaryAvatarSize,
                  height: kSummaryAvatarSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: EnjoyThemeTokens.of(context).fill,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    overflowLabel,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
