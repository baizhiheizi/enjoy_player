part of 'app_theme.dart';

mixin _AppThemeInputs on _AppThemeBase {
  late final BorderRadius inputRadius = BorderRadius.circular(t.radiusControl);

  OutlineInputBorder inputBorder(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: inputRadius,
      borderSide: BorderSide(color: color, width: width),
    );
  }

  late final PopupMenuThemeData popupMenuTheme = PopupMenuThemeData(
    color: t.raised,
    surfaceTintColor: Colors.transparent,
    shadowColor: Colors.black.withValues(alpha: light ? 0.14 : 0.45),
    shape: enjoyShape(t.radiusCard - 2, side: BorderSide(color: t.line)),
    elevation: 6,
    textStyle: tt.bodyMedium,
    labelTextStyle: WidgetStatePropertyAll(tt.bodyMedium),
    menuPadding: EdgeInsets.all(t.space4 + 2),
    position: PopupMenuPosition.under,
    iconColor: cs.onSurfaceVariant,
    iconSize: 18,
  );

  late final TooltipThemeData tooltipTheme = TooltipThemeData(
    decoration: ShapeDecoration(
      color: t.ink,
      shape: enjoyShape(
        t.radiusSm - 1,
        side: light ? BorderSide.none : BorderSide(color: t.line),
      ),
      shadows: t.shadowLift,
    ),
    textStyle: tt.labelSmall?.copyWith(
      color: t.ground,
      fontSize: 12,
      fontWeight: FontWeight.w500,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    waitDuration: const Duration(milliseconds: 450),
    preferBelow: true,
    verticalOffset: 18,
  );

  late final InputDecorationThemeData inputDecorationTheme =
      InputDecorationThemeData(
        filled: true,
        fillColor: t.paper,
        hoverColor: Colors.transparent,
        border: inputBorder(t.line),
        enabledBorder: inputBorder(t.line),
        disabledBorder: inputBorder(t.line.withValues(alpha: 0.6)),
        focusedBorder: inputBorder(t.original, 1.5),
        errorBorder: inputBorder(cs.error.withValues(alpha: 0.7)),
        focusedErrorBorder: inputBorder(cs.error, 1.5),
        contentPadding: EdgeInsets.symmetric(
          horizontal: t.space12 + 2,
          vertical: t.space12,
        ),
        isDense: false,
        hintStyle: tt.bodyMedium?.copyWith(color: t.ink3),
        labelStyle: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        floatingLabelStyle: tt.labelLarge?.copyWith(
          color: t.ink2,
          fontWeight: FontWeight.w600,
        ),
        helperStyle: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        errorStyle: tt.bodySmall?.copyWith(color: cs.error),
        prefixIconColor: cs.onSurfaceVariant,
        suffixIconColor: cs.onSurfaceVariant,
        prefixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 36,
        ),
        focusColor: focus,
      );
}
