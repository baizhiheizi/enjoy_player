/// Import chooser menu / sheet for Home / Library.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/anchored_popover_route.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/library/presentation/library_local_import_actions.dart';
import 'package:enjoy_player/features/library/presentation/library_youtube_import_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Import chooser: file, YouTube URL, or Craft. Desktop windows with an
/// [anchor] (the Import button) get a menu dropped under it; otherwise a
/// bottom sheet.
Future<void> showImportChooser(
  BuildContext context,
  WidgetRef ref, {
  BuildContext? anchor,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final options = <(IconData, String, VoidCallback)>[
    (
      EnjoyIcons.folder,
      l10n.importFromFile,
      () => unawaited(importMediaFromPicker(context, ref)),
    ),
    (
      EnjoyIcons.videoLibrary,
      l10n.importFromYoutube,
      () => unawaited(importYoutubeFromDialog(context, ref)),
    ),
    (
      EnjoyIcons.sparkle,
      l10n.importCraftFromText,
      () => unawaited(context.push('/craft')),
    ),
  ];

  final anchorBox = anchor?.findRenderObject();
  if (!isMobilePlatform && anchorBox is RenderBox && anchorBox.hasSize) {
    final overlay =
        Navigator.of(anchor!).overlay!.context.findRenderObject()! as RenderBox;
    final topLeft = anchorBox.localToGlobal(
      Offset(0, anchorBox.size.height + 6),
      ancestor: overlay,
    );
    final bottomRight = anchorBox.localToGlobal(
      anchorBox.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );
    final rightInset = (overlay.size.width - bottomRight.dx).clamp(
      12.0,
      overlay.size.width,
    );
    final picked = await Navigator.of(anchor, rootNavigator: true).push<int>(
      AnchoredPopoverRoute<int>(
        barrierLabel: l10n.actionImport,
        insets: (_) => EdgeInsets.only(top: topLeft.dy, right: rightInset),
        slideOffset: const Offset(0, -0.02),
        builder: (menuCtx) {
          final t = EnjoyThemeTokens.of(menuCtx);
          return Material(
            type: MaterialType.transparency,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 228, maxWidth: 292),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: t.raised,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(t.radiusCard),
                    side: BorderSide(color: t.line),
                  ),
                  shadows: t.shadowFloat,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, (icon, label, _)) in options.indexed)
                        EnjoyOptionRow(
                          leading: EnjoyIconTile(
                            icon: icon,
                            size: 28,
                            tone: i == 2
                                ? EnjoyIconTileTone.brand
                                : EnjoyIconTileTone.neutral,
                          ),
                          title: label,
                          showSelectedCheck: false,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          minHeight: 40,
                          onTap: () => Navigator.of(menuCtx).pop(i),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    if (!context.mounted) return;
    if (picked != null) options[picked].$3();
    return;
  }

  await showEnjoySheet<void>(
    context: context,
    builder: (ctx) {
      final t = EnjoyThemeTokens.of(ctx);
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(t.space12, 0, t.space12, t.space12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PaddedSheetDragHandle(),
              for (final (i, (icon, label, onTap)) in options.indexed)
                EnjoyOptionRow(
                  leading: EnjoyIconTile(
                    icon: icon,
                    size: 30,
                    tone: i == 2
                        ? EnjoyIconTileTone.brand
                        : EnjoyIconTileTone.neutral,
                  ),
                  title: label,
                  showSelectedCheck: false,
                  onTap: () {
                    Navigator.pop(ctx);
                    onTap();
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}
