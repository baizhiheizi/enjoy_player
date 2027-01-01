/// Unified Duet pre-flight dialog for cloud ASR generation: language selection
/// plus estimated processing time, credits cost, and current balance.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/format/cached_number_format.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/features/asr/domain/asr_estimate.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// User selection returned from [showAsrPreflightDialog].
final class AsrPreflightSelection {
  const AsrPreflightSelection.autoDetect() : language = null, autoDetect = true;

  const AsrPreflightSelection.explicit(String this.language)
    : autoDetect = false;

  final String? language;
  final bool autoDetect;
}

String formatAsrEta(AppLocalizations l10n, int estimatedSeconds) {
  if (estimatedSeconds < 60) {
    final rounded = ((estimatedSeconds + 4) ~/ 5) * 5;
    return l10n.asrEtaSeconds(rounded < 5 ? 5 : rounded);
  }
  final minutes = (estimatedSeconds / 60).round();
  return l10n.asrEtaMinutes(minutes < 1 ? 1 : minutes);
}

({List<(String, String)> items, String? selected}) _resolveAsrLanguages(
  AppLocalizations l10n,
  String rawInitial,
) {
  final choices = focusLanguageChoices(l10n);
  final items = <(String, String)>[for (final c in choices) (c.value, c.label)];
  final trimmed = rawInitial.trim();
  if (trimmed.isEmpty || tagsEqual(trimmed, kUnknownMediaLanguageTag)) {
    return (items: items, selected: null);
  }
  final normalized = normalizeBcp47Tag(trimmed);
  for (final item in items) {
    if (tagsEqual(item.$1, normalized)) {
      return (items: items, selected: item.$1);
    }
  }
  final primary = primaryLanguageSubtag(normalized);
  for (final item in items) {
    if (primary.isNotEmpty && primaryLanguageSubtag(item.$1) == primary) {
      return (items: items, selected: item.$1);
    }
  }
  items.insert(0, (trimmed, focusLanguageLabel(l10n, trimmed)));
  return (items: items, selected: trimmed);
}

/// Shows the unified Duet ASR pre-flight dialog combining language selection
/// (dropdown + auto-detect) with estimated ETA, credits, and optional balance.
Future<AsrPreflightSelection?> showAsrPreflightDialog(
  BuildContext context, {
  required int mediaDurationSeconds,
  String initialLanguage = '',
  int? remainingCredits,
  Future<int?> Function()? loadRemainingCredits,
}) {
  return showEnjoyDialog<AsrPreflightSelection>(
    context: context,
    builder: (_) => _AsrPreflightDialog(
      mediaDurationSeconds: mediaDurationSeconds,
      initialLanguage: initialLanguage,
      remainingCredits: remainingCredits,
      loadRemainingCredits: loadRemainingCredits,
    ),
  );
}

class _AsrPreflightDialog extends StatefulWidget {
  const _AsrPreflightDialog({
    required this.mediaDurationSeconds,
    required this.initialLanguage,
    this.remainingCredits,
    this.loadRemainingCredits,
  });

  final int mediaDurationSeconds;
  final String initialLanguage;
  final int? remainingCredits;
  final Future<int?> Function()? loadRemainingCredits;

  @override
  State<_AsrPreflightDialog> createState() => _AsrPreflightDialogState();
}

class _AsrPreflightDialogState extends State<_AsrPreflightDialog> {
  String? _selectedLanguage;
  bool _autoDetect = false;
  bool _initialized = false;
  late int? _remainingCredits = widget.remainingCredits;

  @override
  void initState() {
    super.initState();
    final loader = widget.loadRemainingCredits;
    if (_remainingCredits == null && loader != null) {
      unawaited(
        loader().then((value) {
          if (mounted && value != null) {
            setState(() => _remainingCredits = value);
          }
        }),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final l10n = AppLocalizations.of(context)!;
    final resolved = _resolveAsrLanguages(l10n, widget.initialLanguage);
    _selectedLanguage = resolved.selected;
    if (_selectedLanguage == null) {
      _autoDetect = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final estimate = estimateAsrCostAndEta(widget.mediaDurationSeconds);
    final etaLabel = formatAsrEta(l10n, estimate.estimatedSeconds);
    final creditsFormatted = cachedDecimalPattern(locale)
        .format(estimate.estimatedCredits);
    final resolved = _resolveAsrLanguages(
      l10n,
      _selectedLanguage ?? widget.initialLanguage,
    );
    final selected = _selectedLanguage;
    final canConfirm =
        _autoDetect || (selected != null && selected.trim().isNotEmpty);
    final availableWidth = math.max(
      0.0,
      MediaQuery.sizeOf(context).width -
          MediaQuery.paddingOf(context).horizontal -
          96,
    );
    final dialogWidth = math.min(t.modalMaxWidth, availableWidth);
    final balance = _remainingCredits;
    final lowBalance = balance != null && balance < estimate.estimatedCredits;

    return AlertDialog(
      title: Text(
        estimate.isLongForm
            ? l10n.asrLongMediaConfirmTitle
            : l10n.asrPreflightTitle,
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
        child: SizedBox(
          width: dialogWidth,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _AsrStatPill(
                        key: const ValueKey('asr-preflight-eta-pill'),
                        label: l10n.asrPreflightEtaLabel,
                        value: etaLabel,
                        useMono: false,
                      ),
                    ),
                    SizedBox(width: t.space8),
                    Expanded(
                      child: _AsrStatPill(
                        key: const ValueKey('asr-preflight-credits-pill'),
                        label: l10n.asrPreflightCreditsLabel,
                        value: creditsFormatted,
                        useMono: true,
                      ),
                    ),
                  ],
                ),
                if (balance != null) ...[
                  SizedBox(height: t.space8),
                  Row(
                    key: const ValueKey('asr-preflight-balance-row'),
                    children: [
                      Icon(
                        EnjoyIcons.wallet,
                        size: 14,
                        color: lowBalance ? t.scoreWarn : t.ink3,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          l10n.asrPreflightBalanceNote(
                            cachedDecimalPattern(locale).format(balance),
                          ),
                          style: tt.bodySmall?.copyWith(
                            color: lowBalance ? t.scoreWarn : t.ink3,
                            fontWeight: lowBalance
                                ? FontWeight.w600
                                : FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (estimate.isLongForm) ...[
                  SizedBox(height: t.space8),
                  Text(
                    l10n.asrPreflightLongNote(estimate.mediaMinutes),
                    style: tt.bodySmall?.copyWith(color: t.ink2),
                  ),
                ],
                SizedBox(height: t.space16),
                EnjoyPressable(
                  key: const ValueKey('asr-preflight-autodetect-row'),
                  onTap: () => setState(() => _autoDetect = !_autoDetect),
                  borderRadius: BorderRadius.circular(t.radiusControl),
                  washColor: t.sunk,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        EnjoyCheckbox(
                          value: _autoDetect,
                          onChanged: (value) =>
                              setState(() => _autoDetect = value),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.asrLanguageAutoDetect,
                            style: tt.bodyMedium?.copyWith(color: t.ink),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: t.space8),
                EnjoyDropdownField<String>(
                  key: const ValueKey('asr-language-dropdown'),
                  label: l10n.asrLanguageTitle,
                  hint: l10n.asrLanguageAutoDetect,
                  value: selected,
                  items: resolved.items,
                  enabled: !_autoDetect,
                  onChanged: (value) =>
                      setState(() => _selectedLanguage = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        EnjoyButton.secondary(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.asrLongMediaConfirmCancel),
        ),
        EnjoyButton.brand(
          onPressed: canConfirm
              ? () => Navigator.pop(
                  context,
                  _autoDetect
                      ? const AsrPreflightSelection.autoDetect()
                      : AsrPreflightSelection.explicit(selected!),
                )
              : null,
          child: Text(l10n.asrGenerateCta),
        ),
      ],
    );
  }
}

class _AsrStatPill extends StatelessWidget {
  const _AsrStatPill({
    super.key,
    required this.label,
    required this.value,
    required this.useMono,
  });

  final String label;
  final String value;
  final bool useMono;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: t.space12,
        vertical: t.space8 + 2,
      ),
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusControl),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.labelSmall?.copyWith(color: t.ink3),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: useMono
                ? enjoyMonoStyle(
                    context,
                    size: 15,
                    weight: FontWeight.w600,
                    color: t.ink,
                  )
                : tt.titleSmall?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
          ),
        ],
      ),
    );
  }
}
