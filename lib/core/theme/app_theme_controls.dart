part of 'app_theme.dart';

mixin _AppThemeControls on _AppThemeBase {
  SliderThemeData get sliderTheme => SliderThemeData(
    // ignore: deprecated_member_use
    year2023: true,
    trackHeight: 4,
    thumbShape: _EnjoySliderThumbShape(
      radius: 7,
      fillColor: Colors.white,
      borderColor: t.original,
      disabledBorderColor: t.line,
    ),
    overlayShape: SliderComponentShape.noOverlay,
    activeTrackColor: t.original,
    inactiveTrackColor: t.sunk,
    thumbColor: Colors.white,
    overlayColor: Colors.transparent,
    valueIndicatorColor: t.ink,
    valueIndicatorTextStyle: tt.labelSmall?.copyWith(color: t.ground),
  );

  SwitchThemeData get switchTheme => SwitchThemeData(
    thumbIcon: const WidgetStatePropertyAll(Icon(null)),
    thumbColor: WidgetStateProperty.resolveWith((s) {
      if (s.contains(WidgetState.disabled)) {
        return light ? const Color(0xFFF4F4F6) : const Color(0xFF5A5A64);
      }
      return Colors.white;
    }),
    trackColor: WidgetStateProperty.resolveWith((s) {
      if (s.contains(WidgetState.selected)) {
        return s.contains(WidgetState.disabled)
            ? cs.primary.withValues(alpha: 0.4)
            : cs.primary;
      }
      return light ? const Color(0xFFDCDCE3) : const Color(0xFF34343D);
    }),
    trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    trackOutlineWidth: const WidgetStatePropertyAll(0),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    splashRadius: 0,
    padding: EdgeInsets.zero,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  CheckboxThemeData get checkboxTheme => CheckboxThemeData(
    shape: enjoyShape(5),
    side: WidgetStateBorderSide.resolveWith(
      (s) => s.contains(WidgetState.selected)
          ? BorderSide(color: cs.primary, width: 1.5)
          : BorderSide(color: cs.outline, width: 1.5),
    ),
    fillColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? cs.primary : Colors.transparent,
    ),
    checkColor: const WidgetStatePropertyAll(Colors.white),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    splashRadius: 0,
  );

  RadioThemeData get radioTheme => RadioThemeData(
    fillColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? cs.primary : cs.outline,
    ),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    splashRadius: 0,
  );

  ProgressIndicatorThemeData get progressIndicatorTheme =>
      ProgressIndicatorThemeData(
        // ignore: deprecated_member_use
        year2023: true,
        color: cs.primary,
        linearTrackColor: t.sunk,
        circularTrackColor: Colors.transparent,
        linearMinHeight: 3,
        borderRadius: BorderRadius.circular(t.radiusFull),
        strokeCap: StrokeCap.round,
      );

  TextSelectionThemeData get textSelectionTheme => TextSelectionThemeData(
    cursorColor: t.original,
    selectionColor: t.originalSoft,
    selectionHandleColor: t.original,
  );

  PageTransitionsTheme get pageTransitionsTheme => const PageTransitionsTheme(
    builders: {
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: EnjoyGlidePageTransitionsBuilder(),
      TargetPlatform.android: EnjoyGlidePageTransitionsBuilder(),
      TargetPlatform.fuchsia: EnjoyGlidePageTransitionsBuilder(),
      TargetPlatform.linux: EnjoyGlidePageTransitionsBuilder(),
      TargetPlatform.windows: EnjoyGlidePageTransitionsBuilder(),
    },
  );

  ScrollbarThemeData get scrollbarTheme => ScrollbarThemeData(
    thickness: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.hovered) ? 6 : 4,
    ),
    radius: Radius.circular(t.radiusFull),
    thumbColor: WidgetStateProperty.resolveWith(
      (s) => t.ink3.withValues(
        alpha: s.contains(WidgetState.dragged)
            ? 0.62
            : s.contains(WidgetState.hovered)
            ? 0.46
            : 0.26,
      ),
    ),
    crossAxisMargin: 2.5,
    mainAxisMargin: 6,
  );
}

class _EnjoySliderThumbShape extends SliderComponentShape {
  _EnjoySliderThumbShape({
    required this.radius,
    required this.fillColor,
    required this.borderColor,
    required this.disabledBorderColor,
  }) : _shadowPaint = Paint()
         ..color = const Color.fromRGBO(18, 20, 26, 0.16)
         ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
       _fillPaint = Paint()..color = fillColor,
       _enabledStrokePaint = Paint()
         ..color = borderColor
         ..style = PaintingStyle.stroke
         ..strokeWidth = 1.5,
       _disabledStrokePaint = Paint()
         ..color = disabledBorderColor
         ..style = PaintingStyle.stroke
         ..strokeWidth = 1.5;

  final double radius;
  final Color fillColor;
  final Color borderColor;
  final Color disabledBorderColor;
  final Paint _shadowPaint;
  final Paint _fillPaint;
  final Paint _enabledStrokePaint;
  final Paint _disabledStrokePaint;

  @visibleForTesting
  List<Paint> get debugCachedPaints => [
    _shadowPaint,
    _fillPaint,
    _enabledStrokePaint,
    _disabledStrokePaint,
  ];

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      Size.fromRadius(radius);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final enabled = enableAnimation.value > 0.5;
    canvas.drawCircle(center.translate(0, 1), radius, _shadowPaint);
    canvas.drawCircle(center, radius, _fillPaint);
    canvas.drawCircle(
      center,
      radius - 0.75,
      enabled ? _enabledStrokePaint : _disabledStrokePaint,
    );
  }
}

@visibleForTesting
List<Paint>? debugSliderThumbCachedPaints(SliderComponentShape? shape) {
  if (shape is _EnjoySliderThumbShape) {
    return shape.debugCachedPaints;
  }
  return null;
}
