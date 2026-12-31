/// Import chooser menu / sheet for Home / Library.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/anchored_popover_route.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/features/library/presentation/library_local_import_actions.dart';
import 'package:enjoy_player/features/library/presentation/library_youtube_import_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const double _kDesktopMenuMinWidth = 228;
const double _kDesktopMenuMaxWidth = 292;
const double _kDesktopMenuEstimatedHeight = 156;
const double _kWideAnchorThreshold = 320;
const double _kPopoverEdgeMargin = 12;
const double _kPopoverAnchorGap = 6;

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
    final anchorTopLeft = anchorBox.localToGlobal(
      Offset.zero,
      ancestor: overlay,
    );
    final anchorBottomRight = anchorBox.localToGlobal(
      anchorBox.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );
    final isWideAnchor = anchorBox.size.width > _kWideAnchorThreshold;
    final isRtl = Directionality.of(anchor) == TextDirection.rtl;

    final spaceBelow =
        overlay.size.height -
        (anchorBottomRight.dy + _kPopoverAnchorGap + _kPopoverEdgeMargin);
    final spaceAbove =
        anchorTopLeft.dy - _kPopoverAnchorGap - _kPopoverEdgeMargin;
    final openAbove =
        spaceBelow < _kDesktopMenuEstimatedHeight && spaceAbove > spaceBelow;

    final maxHorizontalInset = math.max(
      _kPopoverEdgeMargin,
      overlay.size.width - _kDesktopMenuMaxWidth - _kPopoverEdgeMargin,
    );
    final maxVerticalInset = math.max(
      _kPopoverEdgeMargin,
      overlay.size.height - _kDesktopMenuEstimatedHeight - _kPopoverEdgeMargin,
    );

    final AlignmentGeometry alignment;
    final EdgeInsetsGeometry popoverInsets;
    if (isWideAnchor) {
      final startInset =
          (isRtl ? overlay.size.width - anchorBottomRight.dx : anchorTopLeft.dx)
              .clamp(_kPopoverEdgeMargin, maxHorizontalInset);
      if (openAbove) {
        final bottomInset =
            (overlay.size.height - anchorTopLeft.dy + _kPopoverAnchorGap).clamp(
              _kPopoverEdgeMargin,
              maxVerticalInset,
            );
        alignment = AlignmentDirectional.bottomStart;
        popoverInsets = EdgeInsetsDirectional.only(
          start: startInset,
          bottom: bottomInset,
        );
      } else {
        final topInset = (anchorBottomRight.dy + _kPopoverAnchorGap).clamp(
          _kPopoverEdgeMargin,
          maxVerticalInset,
        );
        alignment = AlignmentDirectional.topStart;
        popoverInsets = EdgeInsetsDirectional.only(
          start: startInset,
          top: topInset,
        );
      }
    } else {
      final endInset =
          (isRtl ? anchorTopLeft.dx : overlay.size.width - anchorBottomRight.dx)
              .clamp(_kPopoverEdgeMargin, maxHorizontalInset);
      if (openAbove) {
        final bottomInset =
            (overlay.size.height - anchorTopLeft.dy + _kPopoverAnchorGap).clamp(
              _kPopoverEdgeMargin,
              maxVerticalInset,
            );
        alignment = AlignmentDirectional.bottomEnd;
        popoverInsets = EdgeInsetsDirectional.only(
          end: endInset,
          bottom: bottomInset,
        );
      } else {
        final topInset = (anchorBottomRight.dy + _kPopoverAnchorGap).clamp(
          _kPopoverEdgeMargin,
          maxVerticalInset,
        );
        alignment = AlignmentDirectional.topEnd;
        popoverInsets = EdgeInsetsDirectional.only(
          end: endInset,
          top: topInset,
        );
      }
    }

    final picked = await Navigator.of(anchor, rootNavigator: true).push<int>(
      AnchoredPopoverRoute<int>(
        barrierLabel: l10n.actionImport,
        alignment: alignment,
        insets: (_) => popoverInsets,
        slideOffset: openAbove ? const Offset(0, 0.02) : const Offset(0, -0.02),
        builder: (menuCtx) {
          final t = EnjoyThemeTokens.of(menuCtx);
          return Material(
            key: const ValueKey<String>('import-chooser-popover'),
            type: MaterialType.transparency,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: _kDesktopMenuMinWidth,
                maxWidth: _kDesktopMenuMaxWidth,
              ),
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
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: t.space12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(title: l10n.actionImport),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: t.space12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
            ],
          ),
        ),
      );
    },
  );
}
