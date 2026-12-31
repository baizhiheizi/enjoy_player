/// Preset and custom month selection for subscription checkout.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selectable_option_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum SubscriptionDurationPreset { oneMonth, oneSeason, oneYear, custom }

const kSubscriptionSeasonMonths = 3;
const kSubscriptionYearMonths = 12;
const kSubscriptionMinCustomMonths = 1;
const kSubscriptionMaxCustomMonths = 12;

class SubscriptionDurationSelector extends StatefulWidget {
  const SubscriptionDurationSelector({
    required this.months,
    required this.onMonthsChanged,
    required this.enabled,
    this.onValidityChanged,
    this.minMonths = kSubscriptionMinCustomMonths,
    super.key,
  });

  final int months;
  final int minMonths;
  final ValueChanged<int> onMonthsChanged;
  final ValueChanged<bool>? onValidityChanged;
  final bool enabled;

  @override
  State<SubscriptionDurationSelector> createState() =>
      _SubscriptionDurationSelectorState();
}

class _SubscriptionDurationSelectorState
    extends State<SubscriptionDurationSelector> {
  late SubscriptionDurationPreset _preset;
  late final TextEditingController _customController;
  bool _customInvalid = false;

  int get _effectiveMinMonths => widget.minMonths.clamp(
    kSubscriptionMinCustomMonths,
    kSubscriptionMaxCustomMonths,
  );

  @override
  void initState() {
    super.initState();
    _preset = _presetForMonths(widget.months);
    _customController = TextEditingController(text: widget.months.toString());
  }

  @override
  void didUpdateWidget(covariant SubscriptionDurationSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.months != widget.months ||
            oldWidget.minMonths != widget.minMonths) &&
        _preset != SubscriptionDurationPreset.custom) {
      _preset = _presetForMonths(widget.months);
    }
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  SubscriptionDurationPreset _presetForMonths(int months) {
    if (months == 1 && _effectiveMinMonths <= 1) {
      return SubscriptionDurationPreset.oneMonth;
    }
    return switch (months) {
      kSubscriptionSeasonMonths => SubscriptionDurationPreset.oneSeason,
      kSubscriptionYearMonths => SubscriptionDurationPreset.oneYear,
      _ => SubscriptionDurationPreset.custom,
    };
  }

  int _monthsForPreset(SubscriptionDurationPreset preset) {
    return switch (preset) {
      SubscriptionDurationPreset.oneMonth => _effectiveMinMonths,
      SubscriptionDurationPreset.oneSeason => kSubscriptionSeasonMonths,
      SubscriptionDurationPreset.oneYear => kSubscriptionYearMonths,
      SubscriptionDurationPreset.custom => widget.months.clamp(
        _effectiveMinMonths,
        kSubscriptionMaxCustomMonths,
      ),
    };
  }

  void _selectPreset(SubscriptionDurationPreset preset) {
    if (!widget.enabled) return;
    setState(() {
      _preset = preset;
      _customInvalid = false;
    });
    widget.onValidityChanged?.call(true);
    if (preset == SubscriptionDurationPreset.custom) {
      final initial = widget.months.clamp(
        _effectiveMinMonths,
        kSubscriptionMaxCustomMonths,
      );
      _customController.text = initial.toString();
      widget.onMonthsChanged(initial);
      return;
    }
    widget.onMonthsChanged(_monthsForPreset(preset));
  }

  void _stepCustom(int delta) {
    if (!widget.enabled) return;
    final parsed = int.tryParse(_customController.text.trim()) ?? widget.months;
    final next = (parsed + delta).clamp(
      _effectiveMinMonths,
      kSubscriptionMaxCustomMonths,
    );
    _customController.value = TextEditingValue(
      text: next.toString(),
      selection: TextSelection.collapsed(offset: next.toString().length),
    );
    if (_customInvalid) {
      setState(() => _customInvalid = false);
    }
    widget.onValidityChanged?.call(true);
    widget.onMonthsChanged(next);
  }

  void _onCustomChanged(String value) {
    if (_preset != SubscriptionDurationPreset.custom) return;
    final parsed = int.tryParse(value.trim());
    final valid =
        parsed != null &&
        parsed >= _effectiveMinMonths &&
        parsed <= kSubscriptionMaxCustomMonths;
    if (_customInvalid == valid) {
      setState(() => _customInvalid = !valid);
    }
    widget.onValidityChanged?.call(valid);
    if (valid) {
      widget.onMonthsChanged(parsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final min = _effectiveMinMonths;
    final rangeHelper = min == kSubscriptionMinCustomMonths
        ? l10n.subscriptionPurchaseCustomMonthsHelper
        : l10n.subscriptionPurchaseCustomMonthsRangeHelper(
            min,
            kSubscriptionMaxCustomMonths,
          );
    final parsedCurrent = int.tryParse(_customController.text.trim());
    final canDecrement =
        widget.enabled && (parsedCurrent == null || parsedCurrent > min);
    final canIncrement =
        widget.enabled &&
        (parsedCurrent == null || parsedCurrent < kSubscriptionMaxCustomMonths);

    final options = <(SubscriptionDurationPreset, String)>[
      if (min <= 1)
        (
          SubscriptionDurationPreset.oneMonth,
          l10n.subscriptionPurchaseOneMonth,
        ),
      (
        SubscriptionDurationPreset.oneSeason,
        l10n.subscriptionPurchaseOneSeason,
      ),
      (SubscriptionDurationPreset.oneYear, l10n.subscriptionPurchaseOneYear),
      (
        SubscriptionDurationPreset.custom,
        l10n.subscriptionPurchaseCustomDuration,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.subscriptionPurchaseDuration,
          style: tt.titleSmall?.copyWith(color: t.ink),
        ),
        SizedBox(height: t.space8),
        Wrap(
          spacing: t.space8,
          runSpacing: t.space8,
          children: [
            for (final (preset, label) in options)
              _DurationChip(
                label: label,
                selected: _preset == preset,
                enabled: widget.enabled,
                onTap: () => _selectPreset(preset),
              ),
          ],
        ),
        if (_preset == SubscriptionDurationPreset.custom) ...[
          SizedBox(height: t.space12),
          EnjoyLabeledField(
            label: l10n.subscriptionPurchaseCustomMonthsLabel,
            helperText: _customInvalid ? null : rangeHelper,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    EnjoyIconButton(
                      key: const ValueKey('custom-months-decrement'),
                      icon: EnjoyIcons.minus,
                      variant: EnjoyButtonVariant.secondary,
                      tooltip: l10n.subscriptionPurchaseDecreaseMonths,
                      onPressed: canDecrement ? () => _stepCustom(-1) : null,
                    ),
                    SizedBox(width: t.space8),
                    Expanded(
                      child: TextField(
                        controller: _customController,
                        enabled: widget.enabled,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: enjoyMonoStyle(
                          context,
                          size: 15,
                          weight: FontWeight.w600,
                          color: t.ink,
                        ),
                        decoration: InputDecoration(
                          hintText: min == kSubscriptionMinCustomMonths
                              ? l10n.subscriptionPurchaseCustomMonthsHint
                              : '$min–$kSubscriptionMaxCustomMonths',
                          enabledBorder: _customInvalid
                              ? OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    t.radiusControl,
                                  ),
                                  borderSide: BorderSide(color: t.danger),
                                )
                              : null,
                          focusedBorder: _customInvalid
                              ? OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    t.radiusControl,
                                  ),
                                  borderSide: BorderSide(
                                    color: t.danger,
                                    width: 1.5,
                                  ),
                                )
                              : null,
                        ),
                        onChanged: _onCustomChanged,
                      ),
                    ),
                    SizedBox(width: t.space8),
                    EnjoyIconButton(
                      key: const ValueKey('custom-months-increment'),
                      icon: EnjoyIcons.add,
                      variant: EnjoyButtonVariant.secondary,
                      tooltip: l10n.subscriptionPurchaseIncreaseMonths,
                      onPressed: canIncrement ? () => _stepCustom(1) : null,
                    ),
                  ],
                ),
                if (_customInvalid) ...[
                  const SizedBox(height: 6),
                  Text(
                    rangeHelper,
                    key: const ValueKey('custom-months-error'),
                    style: tt.bodySmall?.copyWith(
                      fontSize: 12.5,
                      color: t.danger,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DurationChip extends StatelessWidget {
  const _DurationChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return EnjoySelectableOptionCard(
      selected: selected,
      enabled: enabled,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: t.space16,
          vertical: t.space12,
        ),
        child: Text(
          label,
          style: tt.labelLarge?.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? cs.primary : cs.onSurface,
          ),
        ),
      ),
    );
  }
}
