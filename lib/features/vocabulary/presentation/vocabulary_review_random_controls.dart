part of 'vocabulary_review_options.dart';

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.value,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final radius = BorderRadius.circular(11);
    final minSize = isMobilePlatform ? 44.0 : 40.0;
    return EnjoyPressable(
      onTap: enabled ? onTap : null,
      borderRadius: radius,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: selected ? t.brandSoft : t.sunk,
          shape: RoundedSuperellipseBorder(
            borderRadius: radius,
            side: BorderSide(color: selected ? t.brandInk : t.line),
          ),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: minSize, minHeight: minSize),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              widthFactor: 1,
              child: Text(
                '$value',
                style: enjoyMonoStyle(
                  context,
                  size: 13,
                  weight: FontWeight.w600,
                  color: !enabled
                      ? t.ink3.withValues(alpha: 0.45)
                      : selected
                      ? t.brandInk
                      : t.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CountStepper extends StatelessWidget {
  const _CountStepper({
    required this.value,
    required this.maxValue,
    required this.onChanged,
  });

  final int value;
  final int maxValue;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final stepSize = isMobilePlatform ? 44.0 : 40.0;

    Widget step(String label, String glyph, int next, bool enabled) {
      return Semantics(
        button: true,
        label: label,
        enabled: enabled,
        excludeSemantics: true,
        child: EnjoyPressable(
          onTap: enabled ? () => onChanged(next) : null,
          child: SizedBox(
            width: stepSize,
            height: stepSize,
            child: Center(
              child: Text(
                glyph,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontSize: 16,
                  color: enabled ? t.ink2 : t.ink3.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final minusNext = math.max(_kMinRandomCount, value - _kRandomStep);
    final plusNext = math.min(maxValue, value + _kRandomStep);
    final canMinus = value > _kMinRandomCount;
    final canPlus = value < maxValue;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          step(l10n.vocabularyFewer, '−', minusNext, canMinus),
          SizedBox(
            width: 40,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: enjoyMonoStyle(context, size: 13.5, color: t.ink),
            ),
          ),
          step(l10n.vocabularyMore, '+', plusNext, canPlus),
        ],
      ),
    );
  }
}
