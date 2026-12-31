/// Shared modal bottom sheet and dialog chrome (barrier, shape, max width).
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:enjoy_player/core/theme/colors.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:material_ui/material_ui.dart';

Color enjoyModalBarrierColor([BuildContext? context]) {
  final light =
      context != null && Theme.of(context).brightness == Brightness.light;
  return light ? AppColors.scrimLight : AppColors.scrimDark;
}

/// Whether [context] should use a compact bottom sheet vs a centered modal.
///
/// Uses [EnjoyThemeTokens.breakpointCompact] (600) against the current width.
@visibleForTesting
bool enjoyUseCompactSheet(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  return width < EnjoyThemeTokens.of(context).breakpointCompact;
}

/// Standard Enjoy modal bottom sheet (drag handle left to sheet content).
///
/// Defaults to [useRootNavigator] `true` so the sheet paints above the
/// permanent player surface host (ADR-0057 / ADR-0065). Pass `false` only
/// for intentional shell-scoped presentation.
Future<T?> showEnjoySheet<T>({
  required BuildContext context,
  required Widget Function(BuildContext context) builder,
  bool isScrollControlled = false,
  bool useRootNavigator = true,
  bool useSafeArea = true,
}) {
  final t = EnjoyThemeTokens.of(context);
  final light = Theme.of(context).brightness == Brightness.light;
  final topRadius = t.radius2xl;
  final shape = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(topRadius)),
  );
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useRootNavigator: useRootNavigator,
    useSafeArea: useSafeArea,
    showDragHandle: false,
    backgroundColor: t.raised,
    barrierColor: enjoyModalBarrierColor(context),
    clipBehavior: Clip.antiAlias,
    shape: shape,
    builder: light
        ? builder
        : (sheetContext) => CustomPaint(
            foregroundPainter: _SheetTopHairlinePainter(
              shape: shape,
              radius: topRadius,
              color: t.line,
            ),
            child: builder(sheetContext),
          ),
  );
}

class _SheetTopHairlinePainter extends CustomPainter {
  _SheetTopHairlinePainter({
    required this.shape,
    required this.radius,
    required this.color,
  });

  final RoundedSuperellipseBorder shape;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || radius <= 0) return;
    final clipHeight = math.min(radius, size.height);
    final strokeRect = (Offset.zero & size).deflate(0.5);
    final path = shape.getOuterPath(strokeRect);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = ui.Gradient.linear(Offset.zero, Offset(0, clipHeight), [
        color,
        color.withValues(alpha: 0),
      ]);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, clipHeight));
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SheetTopHairlinePainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.radius != radius ||
      oldDelegate.color != color;
}

@visibleForTesting
({Color color, double radius})? debugSheetTopHairline(CustomPainter? painter) {
  if (painter is _SheetTopHairlinePainter) {
    return (color: painter.color, radius: painter.radius);
  }
  return null;
}

Future<T?> _showEnjoyAnimatedDialog<T>({
  required BuildContext context,
  required Widget Function(BuildContext context) builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  final instant = MediaQuery.disableAnimationsOf(context);
  final barrierLabel =
      Localizations.of<MaterialLocalizations>(
        context,
        MaterialLocalizations,
      )?.modalBarrierDismissLabel ??
      'Dismiss';
  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel,
    barrierColor: enjoyModalBarrierColor(context),
    transitionDuration: instant
        ? Duration.zero
        : const Duration(milliseconds: 200),
    pageBuilder: (ctx, _, _) => builder(ctx),
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      if (instant) return child;
      final isClosing = animation.status == AnimationStatus.reverse;
      final curved = CurvedAnimation(
        parent: animation,
        curve: isClosing ? Curves.easeInCubic : EnjoyThemeTokens.ease,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.965, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Adaptive Enjoy sheet: bottom sheet on compact widths, centered dialog on wide.
///
/// Same barrier color and surface styling as [showEnjoySheet] / [showEnjoyDialog].
/// Defaults to [useRootNavigator] `true` (ADR-0065).
Future<T?> showEnjoyAdaptiveSheet<T>({
  required BuildContext context,
  required Widget Function(BuildContext context) builder,
  bool isScrollControlled = true,
  bool useRootNavigator = true,
  bool useSafeArea = true,
  bool barrierDismissible = true,
}) {
  if (enjoyUseCompactSheet(context)) {
    return showEnjoySheet<T>(
      context: context,
      builder: builder,
      isScrollControlled: isScrollControlled,
      useRootNavigator: useRootNavigator,
      useSafeArea: useSafeArea,
    );
  }

  final t = EnjoyThemeTokens.of(context);
  return _showEnjoyAnimatedDialog<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: barrierDismissible,
    builder: (ctx) {
      return Dialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: t.space24,
          vertical: t.space24,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: t.modalMaxWidthLarge,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: builder(ctx),
        ),
      );
    },
  );
}

/// Centered [AlertDialog] with token max width on content and shared scrim.
///
/// Defaults to [useRootNavigator] `true` (ADR-0065).
Future<T?> showEnjoyAlertDialog<T>({
  required BuildContext context,
  Widget? title,
  Widget? content,
  List<Widget>? actions,
  List<Widget> Function(BuildContext dialogContext)? actionsBuilder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  final t = EnjoyThemeTokens.of(context);
  return _showEnjoyAnimatedDialog<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: barrierDismissible,
    builder: (ctx) {
      final resolved = actions ?? actionsBuilder?.call(ctx);
      return AlertDialog(
        title: title,
        content: content == null
            ? null
            : ConstrainedBox(
                constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
                child: content,
              ),
        actions: resolved,
      );
    },
  );
}

/// Yes / no confirmation: a secondary Cancel and a confirm button that is
/// [EnjoyButton.destructive] when [destructive], else [EnjoyButton.brand].
/// Resolves `true` only when the user confirms.
///
/// With [deemphasizeConfirm] — the guardrail layout for high-stakes
/// destructive confirmations — the confirm action renders as a low-emphasis
/// error text button leading a primary safe action. It implies
/// [destructive]: the confirm action always means the harmful choice, and
/// the result contract is unchanged.
Future<bool> showEnjoyConfirmDialog({
  required BuildContext context,
  required String title,
  required String confirmLabel,
  String? message,
  Widget? content,
  String? cancelLabel,
  bool destructive = false,
  bool deemphasizeConfirm = false,
  bool useRootNavigator = true,
}) async {
  final confirmed = await showEnjoyAlertDialog<bool>(
    context: context,
    useRootNavigator: useRootNavigator,
    title: Text(title),
    content: content ?? (message == null ? null : Text(message)),
    actionsBuilder: (ctx) {
      final resolvedCancel =
          cancelLabel ?? MaterialLocalizations.of(ctx).cancelButtonLabel;
      final destructiveConfirm = destructive || deemphasizeConfirm;
      if (deemphasizeConfirm) {
        return [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
          EnjoyButton.primary(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(resolvedCancel),
          ),
        ];
      }
      return [
        EnjoyButton.secondary(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(resolvedCancel),
        ),
        destructiveConfirm
            ? EnjoyButton.destructive(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(confirmLabel),
              )
            : EnjoyButton.brand(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(confirmLabel),
              ),
      ];
    },
  );
  return confirmed ?? false;
}

/// [showDialog] with Enjoy scrim (e.g. custom [Dialog] / loading states).
///
/// Defaults to [useRootNavigator] `true` so dialogs clear the permanent
/// player surface host (ADR-0057 / ADR-0065). Pass `false` only for
/// intentional shell-scoped presentation.
Future<T?> showEnjoyDialog<T>({
  required BuildContext context,
  required Widget Function(BuildContext context) builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  return _showEnjoyAnimatedDialog<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: barrierDismissible,
    builder: builder,
  );
}
