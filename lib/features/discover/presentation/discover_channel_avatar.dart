/// Circular channel avatar with generative fallback (Discover UI).
library;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:enjoy_player/core/theme/generative_media_cover.dart';
import 'package:material_ui/material_ui.dart';

class DiscoverChannelAvatar extends StatelessWidget {
  const DiscoverChannelAvatar({
    required this.displayName,
    required this.seed,
    required this.size,
    this.url,
    super.key,
  });

  final String? url;
  final String displayName;
  final String seed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = coverPaletteForSeed(seed);
    final bg =
        Color.lerp(palette.background, palette.gradientStart, 0.28) ??
        palette.background;
    final trimmed = displayName.trim();
    final initial = trimmed.isNotEmpty
        ? trimmed.characters.first.toUpperCase()
        : '?';

    Widget fallback() {
      return ColoredBox(
        color: bg,
        child: Center(
          child: Text(
            initial,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: size * 0.4,
              height: 1,
            ),
          ),
        ),
      );
    }

    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: url != null
            ? CachedNetworkImage(
                imageUrl: url!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                memCacheWidth: (size * 3).round(),
                errorWidget: (_, _, _) => fallback(),
                placeholder: (_, _) => fallback(),
              )
            : fallback(),
      ),
    );
  }
}
