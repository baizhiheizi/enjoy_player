/// Shared dialog: choose a language before importing a subtitle file or
/// generating an ASR transcript.
library;

import 'dart:math' as math;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/domain/subtitle/subtitle_filename.dart';

/// Language choice for ASR generation. A null [language] requests auto-detect.
final class AsrLanguageSelection {
  const AsrLanguageSelection.autoDetect() : language = null;

  const AsrLanguageSelection.explicit(this.language);

  final String? language;
}

({List<(String, String)> items, String? selected}) _resolveLanguageChoices(
  AppLocalizations l10n,
  String rawInitial, {
  required bool includeUnknown,
}) {
  final choices = includeUnknown
      ? mediaLanguageChoices(l10n)
      : focusLanguageChoices(l10n);
  final items = <(String, String)>[for (final c in choices) (c.value, c.label)];
  final trimmed = rawInitial.trim();
  if (trimmed.isEmpty) {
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

/// Returns chosen language tag, or null if cancelled.
Future<String?> showImportSubtitleLanguageDialog(
  BuildContext context, {
  required String initialLanguage,
}) {
  return showEnjoyDialog<String>(
    context: context,
    builder: (_) =>
        _ImportSubtitleLanguageDialog(initialLanguage: initialLanguage),
  );
}

class _ImportSubtitleLanguageDialog extends StatefulWidget {
  const _ImportSubtitleLanguageDialog({required this.initialLanguage});

  final String initialLanguage;

  @override
  State<_ImportSubtitleLanguageDialog> createState() =>
      _ImportSubtitleLanguageDialogState();
}

class _ImportSubtitleLanguageDialogState
    extends State<_ImportSubtitleLanguageDialog> {
  String? _selectedLanguage;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final l10n = AppLocalizations.of(context)!;
    _selectedLanguage = _resolveLanguageChoices(
      l10n,
      widget.initialLanguage,
      includeUnknown: true,
    ).selected;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final resolved = _resolveLanguageChoices(
      l10n,
      _selectedLanguage ?? widget.initialLanguage,
      includeUnknown: true,
    );
    final selected = _selectedLanguage;
    final canConfirm = selected != null && selected.trim().isNotEmpty;

    final dialogWidth = math.min(
      t.modalMaxWidth,
      math.max(240.0, MediaQuery.sizeOf(context).width - 88),
    );

    return AlertDialog(
      title: Text(l10n.subtitlesImportLanguageTitle),
      content: SizedBox(
        width: dialogWidth,
        child: EnjoyDropdownField<String>(
          key: const ValueKey('import-subtitle-language-dropdown'),
          label: l10n.subtitlesImportLanguageFieldLabel,
          helperText: l10n.subtitlesImportLanguageHint,
          value: selected,
          items: resolved.items,
          onChanged: (value) => setState(() => _selectedLanguage = value),
        ),
      ),
      actions: [
        EnjoyButton.secondary(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        EnjoyButton.brand(
          onPressed: canConfirm ? () => Navigator.pop(context, selected) : null,
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}

/// Lets the learner choose an ASR language or ask the provider to auto-detect.
Future<AsrLanguageSelection?> showAsrLanguageDialog(
  BuildContext context, {
  required String initialLanguage,
}) {
  return showEnjoyDialog<AsrLanguageSelection>(
    context: context,
    builder: (_) => _AsrLanguageDialog(initialLanguage: initialLanguage),
  );
}

class _AsrLanguageDialog extends StatefulWidget {
  const _AsrLanguageDialog({required this.initialLanguage});

  final String initialLanguage;

  @override
  State<_AsrLanguageDialog> createState() => _AsrLanguageDialogState();
}

class _AsrLanguageDialogState extends State<_AsrLanguageDialog> {
  String? _selectedLanguage;
  bool _initialized = false;
  bool _autoDetect = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final l10n = AppLocalizations.of(context)!;
    _selectedLanguage = _resolveLanguageChoices(
      l10n,
      widget.initialLanguage,
      includeUnknown: false,
    ).selected;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final resolved = _resolveLanguageChoices(
      l10n,
      _selectedLanguage ?? widget.initialLanguage,
      includeUnknown: false,
    );
    final selected = _selectedLanguage;
    final canConfirm =
        _autoDetect || (selected != null && selected.trim().isNotEmpty);

    final dialogWidth = math.min(
      t.modalMaxWidth,
      math.max(240.0, MediaQuery.sizeOf(context).width - 88),
    );

    return AlertDialog(
      title: Text(l10n.asrLanguageTitle),
      content: SizedBox(
        width: dialogWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EnjoyPressable(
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
                      onChanged: (value) => setState(() => _autoDetect = value),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.asrLanguageAutoDetect,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: t.ink),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: t.space8),
            EnjoyDropdownField<String>(
              key: const ValueKey('asr-language-dropdown'),
              label: l10n.subtitlesImportLanguageFieldLabel,
              value: selected,
              items: resolved.items,
              enabled: !_autoDetect,
              onChanged: (value) => setState(() => _selectedLanguage = value),
            ),
          ],
        ),
      ),
      actions: [
        EnjoyButton.secondary(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        EnjoyButton.brand(
          onPressed: canConfirm
              ? () => Navigator.pop(
                  context,
                  _autoDetect
                      ? const AsrLanguageSelection.autoDetect()
                      : AsrLanguageSelection.explicit(selected!),
                )
              : null,
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}
