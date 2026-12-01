import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';

/// Grabber for modal bottom sheets (36×4 capsule, Duet).
///
/// Use with [showModalBottomSheet] `showDragHandle: false` and prefer
/// [PaddedSheetDragHandle] for the standard vertical inset above sheet headers.
class SheetDragHandle extends StatelessWidget {
  const SheetDragHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Container(
      width: 36,
      height: 4,
      decoration: BoxDecoration(
        color: t.ink3.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

/// [SheetDragHandle] wrapped with the shared vertical padding used on Enjoy
/// sheet chrome (subtitle track picker, pronunciation assessment, …).
class PaddedSheetDragHandle extends StatelessWidget {
  const PaddedSheetDragHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(top: t.space8 + 2, bottom: t.space12),
      child: const Center(child: SheetDragHandle()),
    );
  }
}
