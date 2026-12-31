/// Source / target language pills + swap for the dictionary lookup sheet.
library;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/language_choice_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class LookupLanguagePickerRow extends StatelessWidget {
  const LookupLanguagePickerRow({
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.onSourceChanged,
    required this.onTargetChanged,
    required this.onSwap,
    this.learningTag,
    super.key,
  });

  final String sourceLanguage;
  final String targetLanguage;
  final ValueChanged<String> onSourceChanged;
  final ValueChanged<String> onTargetChanged;
  final VoidCallback onSwap;

  /// Learner's learning language tag (used to pre-sort the option list with
  /// the user's learning language first). Falls back to the source language
  /// when null.
  final String? learningTag;

  String _label(String tag) =>
      kLookupLanguageLabels[normalizeBcp47Tag(tag)] ?? normalizeBcp47Tag(tag);

  List<LanguageChoiceOption> _sourceOptions() {
    final learn = learningTag ?? sourceLanguage;
    return sortLookupLanguages(
      kSupportedLookupLanguageTags,
      learningTag: learn,
    ).map((v) => LanguageChoiceOption(value: v, label: _label(v))).toList();
  }

  Future<void> _pickSource(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showLanguageChoiceSheet(
      context: context,
      title: l10n.lookupPickSourceTitle,
      options: _sourceOptions(),
      selectedValue: sourceLanguage,
    );
    if (picked != null && !tagsEqual(picked, sourceLanguage)) {
      onSourceChanged(picked);
      if (tagsEqual(picked, targetLanguage)) {
        final other = kSupportedLookupLanguageTags.firstWhere(
          (t) => !tagsEqual(t, picked),
          orElse: () => targetLanguage,
        );
        if (!tagsEqual(other, targetLanguage)) onTargetChanged(other);
      }
    }
  }

  Future<void> _pickTarget(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final learn = learningTag ?? sourceLanguage;
    final allowed = sortLookupLanguages(
      kSupportedLookupLanguageTags
          .where((t) => !tagsEqual(t, sourceLanguage))
          .toList(growable: false),
      learningTag: learn,
    );
    if (allowed.isEmpty) return;
    final options = allowed
        .map((v) => LanguageChoiceOption(value: v, label: _label(v)))
        .toList(growable: false);
    final picked = await showLanguageChoiceSheet(
      context: context,
      title: l10n.lookupPickTargetTitle,
      options: options,
      selectedValue: targetLanguage,
    );
    if (picked != null && !tagsEqual(picked, targetLanguage)) {
      onTargetChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    final canSwap = !tagsEqual(sourceLanguage, targetLanguage);
    final targetChoices = kSupportedLookupLanguageTags
        .where((x) => !tagsEqual(x, sourceLanguage))
        .toList(growable: false);

    final r = t.radiusControl;
    final outerRadius = BorderRadius.circular(r);
    final barHeight = t.segmentHeight;

    Widget verticalRule() {
      return Container(
        width: 1,
        margin: EdgeInsets.symmetric(vertical: t.space8),
        color: t.line,
      );
    }

    Widget segment({
      required BorderRadiusDirectional borderRadius,
      required String semanticsLabel,
      required String text,
      required VoidCallback? onTap,
    }) {
      return EnjoyPressable(
        borderRadius: borderRadius,
        onTap: onTap,
        semanticsLabel: semanticsLabel,
        child: SizedBox(
          height: barHeight,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: t.space12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: tt.labelLarge?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: t.ink,
                    ),
                  ),
                ),
                SizedBox(width: t.space4),
                Icon(EnjoyIcons.chevronDown, size: 15, color: t.ink3),
              ],
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: outerRadius,
          side: BorderSide(color: t.line),
        ),
      ),
      child: ClipRSuperellipse(
        borderRadius: outerRadius,
        child: SizedBox(
          height: barHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: segment(
                  borderRadius: BorderRadiusDirectional.horizontal(
                    start: Radius.circular(r),
                  ),
                  semanticsLabel: l10n.lookupSourceLanguage,
                  text: _label(sourceLanguage),
                  onTap: () => _pickSource(context),
                ),
              ),
              verticalRule(),
              Tooltip(
                message: l10n.lookupSwapLanguages,
                child: EnjoyPressable(
                  borderRadius: BorderRadius.zero,
                  onTap: canSwap ? onSwap : null,
                  semanticsLabel: l10n.lookupSwapLanguages,
                  child: SizedBox(
                    width: 40,
                    child: Center(
                      child: Icon(
                        EnjoyIcons.swap,
                        size: 18,
                        color: canSwap ? t.ink2 : t.ink3.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
              ),
              verticalRule(),
              Expanded(
                child: segment(
                  borderRadius: BorderRadiusDirectional.horizontal(
                    end: Radius.circular(r),
                  ),
                  semanticsLabel: l10n.lookupTargetLanguage,
                  text: _label(targetLanguage),
                  onTap: targetChoices.isEmpty
                      ? null
                      : () => _pickTarget(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
