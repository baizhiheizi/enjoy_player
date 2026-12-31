/// Shared press, hover-notifier, and mobile context-menu wrapper for media cards.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/helpers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Wraps a media card in [EnjoyPressable], owning the hover [ValueNotifier]
/// and the mobile long-press actions/delete sheet wiring.
class MediaCardPressable extends StatefulWidget {
  const MediaCardPressable({
    super.key,
    required this.onTap,
    required this.borderRadius,
    required this.pressedScale,
    this.showHoverWash = true,
    this.onMoreActions,
    this.onDelete,
    this.deleteTooltip,
    required this.builder,
  });

  final VoidCallback onTap;
  final BorderRadius borderRadius;
  final double pressedScale;
  final bool showHoverWash;
  final VoidCallback? onMoreActions;
  final VoidCallback? onDelete;
  final String? deleteTooltip;
  final Widget Function(BuildContext context, ValueListenable<bool> hover)
  builder;

  @override
  State<MediaCardPressable> createState() => _MediaCardPressableState();
}

class _MediaCardPressableState extends State<MediaCardPressable> {
  final _hover = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hover.dispose();
    super.dispose();
  }

  VoidCallback? _resolveLongPress(BuildContext context) {
    if (!isMobilePlatform) return null;
    if (widget.onMoreActions != null) {
      return () {
        Haptics.impactMedium(context);
        widget.onMoreActions!();
      };
    }
    if (widget.onDelete != null) {
      return () => showMediaCardMobileDeleteMenu(
        context,
        onDelete: widget.onDelete!,
        label: widget.deleteTooltip,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return EnjoyPressable(
      onTap: widget.onTap,
      onLongPress: _resolveLongPress(context),
      onHoverChanged: (h) => _hover.value = h,
      showHoverWash: widget.showHoverWash,
      pressedScale: widget.pressedScale,
      borderRadius: widget.borderRadius,
      child: widget.builder(context, _hover),
    );
  }
}
