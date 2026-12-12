/// Preset and custom month selection for subscription checkout.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selectable_option_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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
    this.minMonths = kSubscriptionMinCustomMonths,
    super.key,
  });

  final int months;
  final int minMonths;
  final ValueChanged<int> onMonthsChanged;
  final bool enabled;

  @override
  State<SubscriptionDurationSelector> createState() =>
      _SubscriptionDurationSelectorState();
}

class _SubscriptionDurationSelectorState
    extends State<SubscriptionDurationSelector> {
  late SubscriptionDurationPreset _preset;
  late final TextEditingController _customController;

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
      SubscriptionDurationPreset.custom => _parseCustomMonths(),
    };
  }

  int _parseCustomMonths() {
    final parsed = int.tryParse(_customController.text.trim());
    if (parsed == null) {
      return widget.months.clamp(
        _effectiveMinMonths,
        kSubscriptionMaxCustomMonths,
      );
    }
    return parsed.clamp(_effectiveMinMonths, kSubscriptionMaxCustomMonths);
  }

  void _selectPreset(SubscriptionDurationPreset preset) {
    if (!widget.enabled) return;
    setState(() => _preset = preset);
    if (preset == SubscriptionDurationPreset.custom) {
      _customController.text = widget.months
          .clamp(_effectiveMinMonths, kSubscriptionMaxCustomMonths)
          .toString();
      widget.onMonthsChanged(_parseCustomMonths());
      return;
    }
    widget.onMonthsChanged(_monthsForPreset(preset));
  }

  void _onCustomChanged(String value) {
    if (_preset != SubscriptionDurationPreset.custom) return;
    widget.onMonthsChanged(_parseCustomMonths());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final min = _effectiveMinMonths;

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
        Text(l10n.subscriptionPurchaseDuration, style: tt.titleSmall),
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
          TextField(
            controller: _customController,
            enabled: widget.enabled,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: l10n.subscriptionPurchaseCustomMonthsLabel,
              hintText: min == kSubscriptionMinCustomMonths
                  ? l10n.subscriptionPurchaseCustomMonthsHint
                  : '$min–$kSubscriptionMaxCustomMonths',
              helperText: min == kSubscriptionMinCustomMonths
                  ? l10n.subscriptionPurchaseCustomMonthsHelper
                  : l10n.subscriptionPurchaseCustomMonthsRangeHelper(
                      min,
                      kSubscriptionMaxCustomMonths,
                    ),
            ),
            onChanged: _onCustomChanged,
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
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? cs.primary : cs.onSurface,
          ),
        ),
      ),
    );
  }
}
