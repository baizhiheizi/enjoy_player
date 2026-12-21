/// Add word: manual vocabulary entry with an optional sentence.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/features/lookup/application/lookup_target_languages.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_language_picker_row.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_normalize.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

final _log = logNamed('Vocabulary');

const double _kContentMaxWidth = 440;

/// Bottom sheet on phones, centered dialog on wide panes.
Future<void> showVocabularyAddWordSheet(BuildContext context) {
  final isSheet =
      MediaQuery.sizeOf(context).width <
      EnjoyThemeTokens.of(context).breakpointCompact;
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => VocabularyAddWordSheet(isSheet: isSheet),
  );
}

/// The manual-entry form: a word plus its source → target language pair.
///
/// The pair starts at the learner's learning → native languages, the same
/// defaults a transcript lookup resolves to.
class VocabularyAddWordSheet extends ConsumerStatefulWidget {
  const VocabularyAddWordSheet({required this.isSheet, super.key});

  /// True under [showEnjoySheet] (drag handle + keyboard inset), false when
  /// presented as a centered dialog.
  final bool isSheet;

  @override
  ConsumerState<VocabularyAddWordSheet> createState() =>
      _VocabularyAddWordSheetState();
}

class _VocabularyAddWordSheetState
    extends ConsumerState<VocabularyAddWordSheet> {
  final _wordController = TextEditingController();
  final _sentenceController = TextEditingController();
  final _sentenceFocus = FocusNode();
  var _showSentence = false;
  var _learningTag = kDefaultLearningLanguageTag;
  late String _sourceLanguage;
  late String _targetLanguage;
  var _submitting = false;
  var _languagesPicked = false;

  @override
  void initState() {
    super.initState();
    _applyProfileLanguages(ref.read(appPreferencesCtrlProvider).valueOrNull);
  }

  @override
  void dispose() {
    _wordController.dispose();
    _sentenceController.dispose();
    _sentenceFocus.dispose();
    super.dispose();
  }

  bool get _canSubmit => !_submitting && hasWordContent(_wordController.text);

  /// Learning → native, the pair a transcript lookup resolves to.
  void _applyProfileLanguages(AppPreferencesState? prefs) {
    _learningTag =
        prefs?.effectiveLearningLanguage ?? kDefaultLearningLanguageTag;
    _sourceLanguage = resolveLookupSource(null, learningTag: _learningTag);
    _targetLanguage = resolveLookupTarget(
      prefs?.effectiveNativeLanguage,
      learningTag: _learningTag,
      sourceLanguage: _sourceLanguage,
    );
  }

  void _pickLanguages(VoidCallback change) {
    if (_submitting) return;
    setState(() {
      _languagesPicked = true;
      change();
    });
  }

  void _changeSource(String next) =>
      _pickLanguages(() => _sourceLanguage = next);

  void _changeTarget(String next) =>
      _pickLanguages(() => _targetLanguage = next);

  void _swapLanguages() => _pickLanguages(() {
    final previousSource = _sourceLanguage;
    _sourceLanguage = _targetLanguage;
    _targetLanguage = previousSource;
  });

  void _releaseKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _submitting = true);
    try {
      final result = await ref
          .read(vocabularyRepositoryProvider)
          .addWord(
            word: _wordController.text,
            sentence: _sentenceController.text,
            language: _sourceLanguage,
            targetLanguage: _targetLanguage,
          );
      if (!mounted) return;
      if (result.created) {
        AppNotice.success(context, l10n.vocabularyWordAdded);
      } else if (result.sentenceAdded) {
        AppNotice.success(context, l10n.vocabularySentenceAdded);
      } else {
        AppNotice.info(context, l10n.vocabularyAlreadyInVocabulary);
      }
      final route = ModalRoute.of(context);
      if (route == null || route.isCurrent) Navigator.pop(context);
    } catch (e, st) {
      _log.warning('add word failed', e, st);
      if (!mounted) return;
      AppNotice.error(context, l10n.vocabularyAddWordFailed);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appPreferencesCtrlProvider, (previous, next) {
      final prefs = next.valueOrNull;
      if (_languagesPicked || prefs == null || prefs == previous?.valueOrNull) {
        return;
      }
      setState(() => _applyProfileLanguages(prefs));
    });

    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final theme = Theme.of(context);
    final isSheet = widget.isSheet;
    final keyboardInset = isSheet
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;

    return PopScope(
      canPop: !_submitting,
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboardInset),
        child: SafeArea(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _kContentMaxWidth),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(t.space20, 0, t.space20, t.space24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isSheet)
                    SheetHeader(title: l10n.vocabularyAddWord)
                  else ...[
                    Padding(
                      padding: EdgeInsets.only(top: t.space20),
                      child: Text(
                        l10n.vocabularyAddWord,
                        style:
                            theme.dialogTheme.titleTextStyle ??
                            theme.textTheme.titleLarge,
                      ),
                    ),
                    SizedBox(height: t.space4),
                  ],
                  Text(
                    l10n.vocabularyAddWordDescription,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: t.space16),
                  TextField(
                    key: const ValueKey('vocabulary-add-word-field'),
                    controller: _wordController,
                    autofocus: true,
                    enabled: !_submitting,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => unawaited(_submit()),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: l10n.vocabularyAddWordPlaceholder,
                    ),
                  ),
                  SizedBox(height: t.space12),
                  Listener(
                    onPointerDown: (_) => _releaseKeyboard(),
                    child: LookupLanguagePickerRow(
                      sourceLanguage: _sourceLanguage,
                      targetLanguage: _targetLanguage,
                      learningTag: _learningTag,
                      onSourceChanged: _changeSource,
                      onTargetChanged: _changeTarget,
                      onSwap: _swapLanguages,
                    ),
                  ),
                  SizedBox(height: t.space12),
                  if (_showSentence)
                    TextField(
                      key: const ValueKey('vocabulary-add-sentence-field'),
                      controller: _sentenceController,
                      focusNode: _sentenceFocus,
                      enabled: !_submitting,
                      minLines: 2,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: l10n.vocabularyAddSentence,
                      ),
                    )
                  else
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: EnjoyButton.ghost(
                        onPressed: _submitting
                            ? null
                            : () {
                                setState(() => _showSentence = true);
                                _sentenceFocus.requestFocus();
                              },
                        child: Text(l10n.vocabularyAddSentence),
                      ),
                    ),
                  SizedBox(height: t.space20),
                  Row(
                    children: [
                      EnjoyButton.secondary(
                        onPressed: _submitting
                            ? null
                            : () => Navigator.pop(context),
                        child: Text(l10n.vocabularyCancel),
                      ),
                      const Spacer(),
                      EnjoyButton.brand(
                        onPressed: _canSubmit
                            ? () => unawaited(_submit())
                            : null,
                        child: Text(
                          _submitting
                              ? l10n.vocabularyAdding
                              : l10n.vocabularyAddWord,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
