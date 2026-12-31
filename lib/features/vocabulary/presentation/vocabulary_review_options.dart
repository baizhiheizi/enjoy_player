/// Custom review panel (the `Vocabulary` board's Review tab): pick a review
/// mode — due / all / status / language / random — then start.
library;

import 'dart:math' as math;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_session_selection.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_l10n.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'vocabulary_review_random_controls.dart';

const int _kMinRandomCount = 1;
const int _kMaxRandomCount = 200;
const int _kRandomStep = 5;
const List<int> _kRandomPresets = [10, 20, 30, 50];

class VocabularyCustomReview extends ConsumerStatefulWidget {
  const VocabularyCustomReview({
    super.key,
    required this.onStart,
    this.initialMode = VocabularyReviewMode.due,
  });

  /// Called with a selection whose queue is non-empty.
  final ValueChanged<ReviewSelectionOptions> onStart;
  final VocabularyReviewMode initialMode;

  @override
  ConsumerState<VocabularyCustomReview> createState() =>
      _VocabularyCustomReviewState();
}

class _VocabularyCustomReviewState
    extends ConsumerState<VocabularyCustomReview> {
  late VocabularyReviewMode _mode = widget.initialMode;
  VocabularyStatus _status = VocabularyStatus.new_;
  String? _language;
  int _randomCount = 20;
  String? _error;

  int _effectiveMaxRandom(int itemCount) {
    if (itemCount <= 0) return _kMaxRandomCount;
    return math.min(_kMaxRandomCount, itemCount);
  }

  int _clampedRandom(int itemCount) {
    final maxCount = _effectiveMaxRandom(itemCount);
    return _randomCount.clamp(_kMinRandomCount, maxCount);
  }

  ReviewSelectionOptions _options(
    VocabularyReviewMode mode,
    String? language,
    int itemCount,
  ) => ReviewSelectionOptions(
    mode: mode,
    status: mode == VocabularyReviewMode.byStatus ? _status : null,
    language: mode == VocabularyReviewMode.byLanguage ? language : null,
    randomCount: _clampedRandom(itemCount),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final items = ref.watch(vocabularyItemsProvider).value ?? const [];
    final languages = ref.watch(vocabularyListLanguagesProvider);
    final dueCount = ref.watch(
      vocabularyDuePreviewProvider.select((preview) => preview.count),
    );
    final selectedLanguage =
        _language ?? (languages.isEmpty ? null : languages.first);
    final statusCount = items.where((i) => i.status == _status).length;
    final languageCount = selectedLanguage == null
        ? 0
        : items.where((i) => i.language == selectedLanguage).length;
    final maxRandom = _effectiveMaxRandom(items.length);
    final clampedRandom = _clampedRandom(items.length);
    final randomEffectiveCount = items.isEmpty
        ? 0
        : math.min(clampedRandom, items.length);

    int queueLength(VocabularyReviewMode mode) => switch (mode) {
      VocabularyReviewMode.due => dueCount,
      VocabularyReviewMode.all => items.length,
      VocabularyReviewMode.byStatus => statusCount,
      VocabularyReviewMode.byLanguage => languageCount,
      VocabularyReviewMode.random => randomEffectiveCount,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.vocabularyCustomReview,
          style: enjoyDisplayStyle(context, size: 21, color: t.ink),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.vocabularySelectReviewItems,
          style: tt.bodySmall?.copyWith(fontSize: 12.5, color: t.ink3),
        ),
        const SizedBox(height: 16),
        for (final mode in VocabularyReviewMode.values) ...[
          _ModeTile(
            selected: _mode == mode,
            title: _titleFor(l10n, mode),
            subtitle: _hintFor(l10n, mode),
            count: queueLength(mode),
            onTap: () => setState(() {
              _mode = mode;
              _error = null;
            }),
          ),
          const SizedBox(height: 8),
        ],
        if (_mode == VocabularyReviewMode.byStatus)
          _ChoiceRow<VocabularyStatus>(
            label: l10n.vocabularyFilterStatus,
            value: _status,
            entries: [
              for (final s in VocabularyStatus.values)
                (s, vocabularyStatusLabel(l10n, s)),
            ],
            onChanged: (v) => setState(() {
              _status = v;
              _error = null;
            }),
          ),
        if (_mode == VocabularyReviewMode.byLanguage &&
            selectedLanguage != null)
          _ChoiceRow<String>(
            label: l10n.vocabularyFilterLanguage,
            value: selectedLanguage,
            entries: [
              for (final lang in languages)
                (lang, focusLanguageLabel(l10n, lang)),
            ],
            onChanged: (v) => setState(() {
              _language = v;
              _error = null;
            }),
          ),
        if (_mode == VocabularyReviewMode.random) ...[
          const SizedBox(height: 4),
          Text(
            l10n.vocabularyNumberOfWords,
            style: tt.labelMedium?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: t.ink2,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final preset in _kRandomPresets)
                _PresetChip(
                  value: preset,
                  selected: clampedRandom == preset,
                  enabled: items.isEmpty || preset <= maxRandom,
                  onTap: () => setState(() {
                    _randomCount = preset.clamp(_kMinRandomCount, maxRandom);
                    _error = null;
                  }),
                ),
              _CountStepper(
                value: clampedRandom,
                maxValue: maxRandom,
                onChanged: (v) => setState(() {
                  _randomCount = v;
                  _error = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (_error != null) ...[
          const SizedBox(height: 4),
          Text(_error!, style: tt.bodySmall?.copyWith(color: t.danger)),
        ],
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: EnjoyButton.secondary(
            onPressed: () {
              final options = _options(_mode, selectedLanguage, items.length);
              final queue = buildVocabularySessionQueue(
                items: items,
                options: options,
                now: DateTime.now(),
              );
              if (queue.isEmpty) {
                setState(() => _error = l10n.vocabularyEmptyQueue);
                return;
              }
              widget.onStart(options);
            },
            child: Text(l10n.vocabularyStartReview),
          ),
        ),
      ],
    );
  }

  String _titleFor(AppLocalizations l10n, VocabularyReviewMode mode) =>
      switch (mode) {
        VocabularyReviewMode.due => l10n.vocabularyReviewDueItems,
        VocabularyReviewMode.all => l10n.vocabularyReviewAll,
        VocabularyReviewMode.byStatus => l10n.vocabularyReviewByStatus,
        VocabularyReviewMode.byLanguage => l10n.vocabularyReviewByLanguage,
        VocabularyReviewMode.random => l10n.vocabularyReviewRandom,
      };

  String _hintFor(AppLocalizations l10n, VocabularyReviewMode mode) =>
      switch (mode) {
        VocabularyReviewMode.due => l10n.vocabularyReviewDueHint,
        VocabularyReviewMode.all => l10n.vocabularyReviewAllHint,
        VocabularyReviewMode.byStatus => l10n.vocabularyReviewByStatusHint,
        VocabularyReviewMode.byLanguage => l10n.vocabularyReviewByLanguageHint,
        VocabularyReviewMode.random => l10n.vocabularyReviewRandomHint,
      };
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(t.radiusTile);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: EnjoyPressable(
        onTap: onTap,
        borderRadius: radius,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: selected ? t.brandSoft : Colors.transparent,
            shape: RoundedSuperellipseBorder(
              borderRadius: radius,
              side: BorderSide(color: selected ? t.brandInk : t.line),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? t.brandInk
                          : t.ink3.withValues(alpha: 0.55),
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: t.brandInk,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: tt.titleSmall?.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: tt.bodySmall?.copyWith(
                          fontSize: 12.5,
                          color: t.ink3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '$count',
                  style: enjoyMonoStyle(
                    context,
                    size: 12.5,
                    color: selected ? t.brandInk : t.ink3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.value,
    required this.entries,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<(T, String)> entries;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: EnjoyDropdownField<T>(
        label: label,
        value: value,
        compact: true,
        items: entries,
        onChanged: onChanged,
      ),
    );
  }
}
