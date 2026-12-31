/// Duet action buttons — consistent haptics, sizes, and one brand gradient.
library;

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

part 'enjoy_button_press_feedback.dart';
part 'enjoy_icon_button.dart';

enum EnjoyButtonVariant { brand, primary, secondary, tonal, ghost, destructive }

enum EnjoyButtonSize { small, medium, large }

class EnjoyButton extends StatefulWidget {
  const EnjoyButton._({
    super.key,
    required this.variant,
    required this.onPressed,
    this.icon,
    this.size = EnjoyButtonSize.medium,
    this.expand = false,
    required this.child,
  });

  /// The brand gradient with a white label — the one brand action per screen.
  factory EnjoyButton.brand({
    Key? key,
    required VoidCallback? onPressed,
    required Widget child,
    IconData? icon,
    EnjoyButtonSize size = EnjoyButtonSize.medium,
    bool expand = false,
  }) => EnjoyButton._(
    variant: EnjoyButtonVariant.brand,
    onPressed: onPressed,
    icon: icon,
    size: size,
    expand: expand,
    key: key,
    child: child,
  );

  /// Ink fill (`Choose file`, `Continue with Apple`, `Create`).
  factory EnjoyButton.primary({
    Key? key,
    required VoidCallback? onPressed,
    required Widget child,
    IconData? icon,
    EnjoyButtonSize size = EnjoyButtonSize.medium,
    bool expand = false,
  }) => EnjoyButton._(
    variant: EnjoyButtonVariant.primary,
    onPressed: onPressed,
    icon: icon,
    size: size,
    expand: expand,
    key: key,
    child: child,
  );

  factory EnjoyButton.secondary({
    Key? key,
    required VoidCallback? onPressed,
    required Widget child,
    IconData? icon,
    EnjoyButtonSize size = EnjoyButtonSize.medium,
    bool expand = false,
  }) => EnjoyButton._(
    variant: EnjoyButtonVariant.secondary,
    onPressed: onPressed,
    icon: icon,
    size: size,
    expand: expand,
    key: key,
    child: child,
  );

  /// Legacy name of [secondary]; removed in the D5.1 rename pass.
  factory EnjoyButton.tonal({
    Key? key,
    required VoidCallback? onPressed,
    required Widget child,
    IconData? icon,
    EnjoyButtonSize size = EnjoyButtonSize.medium,
    bool expand = false,
  }) => EnjoyButton._(
    variant: EnjoyButtonVariant.tonal,
    onPressed: onPressed,
    icon: icon,
    size: size,
    expand: expand,
    key: key,
    child: child,
  );

  factory EnjoyButton.ghost({
    Key? key,
    required VoidCallback? onPressed,
    required Widget child,
    IconData? icon,
    EnjoyButtonSize size = EnjoyButtonSize.medium,
    bool expand = false,
  }) => EnjoyButton._(
    variant: EnjoyButtonVariant.ghost,
    onPressed: onPressed,
    icon: icon,
    size: size,
    expand: expand,
    key: key,
    child: child,
  );

  factory EnjoyButton.destructive({
    Key? key,
    required VoidCallback? onPressed,
    required Widget child,
    IconData? icon,
    EnjoyButtonSize size = EnjoyButtonSize.medium,
    bool expand = false,
  }) => EnjoyButton._(
    variant: EnjoyButtonVariant.destructive,
    onPressed: onPressed,
    icon: icon,
    size: size,
    expand: expand,
    key: key,
    child: child,
  );

  final EnjoyButtonVariant variant;
  final VoidCallback? onPressed;
  final Widget child;
  final IconData? icon;
  final EnjoyButtonSize size;

  /// Stretch to the parent's width (form / sheet footers).
  final bool expand;

  @override
  State<EnjoyButton> createState() => _EnjoyButtonState();
}

class _EnjoyButtonState extends State<EnjoyButton>
    with _PressedFeedbackState<EnjoyButton> {
  void _handleTap(BuildContext context) {
    if (widget.onPressed == null) return;
    Haptics.selection(context);
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final light = Theme.of(context).brightness == Brightness.light;

    final (height, hPad, iconSize, fontSize) = switch (widget.size) {
      EnjoyButtonSize.small => (t.controlHeightSm, t.space12, 15.0, 13.0),
      EnjoyButtonSize.medium => (t.controlHeight, t.space16 + 2, 17.0, 14.0),
      EnjoyButtonSize.large => (t.controlHeightLg, t.space24, 18.0, 15.0),
    };

    final label = widget.icon != null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: iconSize),
              SizedBox(width: t.space8 - 1),
              Flexible(child: widget.child),
            ],
          )
        : widget.child;

    final tap = widget.onPressed == null ? null : () => _handleTap(context);
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(t.radiusControl),
    );
    final disabledFg = cs.onSurface.withValues(alpha: 0.36);
    final disabledBg = cs.onSurface.withValues(alpha: light ? 0.06 : 0.08);

    ButtonStyle base({
      required Color background,
      required Color foreground,
      BorderSide? side,
      Color? hoverWash,
      ButtonLayerBuilder? backgroundBuilder,
    }) {
      final wash = hoverWash ?? cs.onSurface;
      return ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? disabledBg : background,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? disabledFg : foreground,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? disabledFg : foreground,
        ),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (backgroundBuilder != null) return Colors.transparent;
          if (states.contains(WidgetState.pressed)) {
            return wash.withValues(alpha: light ? 0.08 : 0.11);
          }
          if (states.contains(WidgetState.hovered)) {
            return wash.withValues(alpha: light ? 0.045 : 0.07);
          }
          if (states.contains(WidgetState.focused)) {
            return wash.withValues(alpha: 0.10);
          }
          return Colors.transparent;
        }),
        side: side == null
            ? null
            : WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.disabled)
                    ? BorderSide(color: t.line)
                    : side,
              ),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: hPad,
            vertical: widget.size == EnjoyButtonSize.small ? 6 : 8,
          ),
        ),
        minimumSize: WidgetStatePropertyAll(
          Size(widget.expand ? double.infinity : 48, height),
        ),
        textStyle: WidgetStatePropertyAll(
          tt.labelLarge?.copyWith(
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            letterSpacing: enjoyLetterSpacing(context, -0.1),
          ),
        ),
        iconSize: WidgetStatePropertyAll(iconSize),
        shape: WidgetStatePropertyAll(shape),
        elevation: const WidgetStatePropertyAll(0),
        splashFactory: NoSplash.splashFactory,
        tapTargetSize: widget.size == EnjoyButtonSize.small
            ? MaterialTapTargetSize.padded
            : MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        backgroundBuilder: backgroundBuilder,
      );
    }

    Widget button;
    switch (widget.variant) {
      case EnjoyButtonVariant.brand:
        button = FilledButton(
          onPressed: tap,
          statesController: _states,
          style: base(
            background: Colors.transparent,
            foreground: Colors.white,
            backgroundBuilder: (context, states, child) => _BrandFill(
              t: t,
              states: states,
              radius: t.radiusControl,
              child: child,
            ),
          ),
          child: label,
        );
      case EnjoyButtonVariant.primary:
        button = FilledButton(
          onPressed: tap,
          statesController: _states,
          style: base(background: t.primary, foreground: t.onPrimary),
          child: label,
        );
        if (light && tap != null) {
          button = DecoratedBox(
            decoration: ShapeDecoration(shape: shape, shadows: t.shadowLift),
            child: button,
          );
        }
      case EnjoyButtonVariant.secondary:
      case EnjoyButtonVariant.tonal:
        final hoverBorder =
            Color.lerp(t.line, t.ink, light ? 0.14 : 0.18) ?? t.line;
        button = FilledButton(
          onPressed: tap,
          statesController: _states,
          style: base(background: t.paper, foreground: cs.onSurface).copyWith(
            side: WidgetStateProperty.resolveWith((s) {
              if (s.contains(WidgetState.disabled)) {
                return BorderSide(color: t.line);
              }
              if (s.contains(WidgetState.hovered)) {
                return BorderSide(color: hoverBorder);
              }
              return BorderSide(color: t.line);
            }),
          ),
          child: label,
        );
        if (light && tap != null) {
          button = DecoratedBox(
            decoration: ShapeDecoration(shape: shape, shadows: t.shadowLift),
            child: button,
          );
        }
      case EnjoyButtonVariant.ghost:
        button = TextButton(
          onPressed: tap,
          statesController: _states,
          style: base(background: Colors.transparent, foreground: t.ink2),
          child: label,
        );
      case EnjoyButtonVariant.destructive:
        button = FilledButton(
          onPressed: tap,
          statesController: _states,
          style: base(background: t.danger, foreground: cs.onError),
          child: label,
        );
    }

    return _wrapPressFeedback(context, t, pressedScale: 0.97, child: button);
  }
}
