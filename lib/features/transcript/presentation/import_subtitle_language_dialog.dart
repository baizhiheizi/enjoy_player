/// Shared dialog: choose BCP-47 language before importing a subtitle file.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

export 'package:enjoy_player/data/subtitle/subtitle_filename.dart';

/// Language choice for ASR generation. A null [language] requests auto-detect.
final class AsrLanguageSelection {
  const AsrLanguageSelection.autoDetect() : language = null;

  const AsrLanguageSelection.explicit(this.language);

  final String? language;
}

/// Returns trimmed language code, or null if cancelled.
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
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialLanguage);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    return AlertDialog(
      title: Text(l10n.subtitlesImportLanguageTitle),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.subtitlesImportLanguageHint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: t.space12),
            EnjoyLabeledField(
              label: l10n.subtitlesImportLanguageFieldLabel,
              child: TextField(
                controller: _controller,
                autofocus: true,
                textCapitalization: TextCapitalization.none,
              ),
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
          onPressed: () => Navigator.pop(context, _controller.text),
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
  late final TextEditingController _controller;
  bool _autoDetect = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialLanguage);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    return AlertDialog(
      title: Text(l10n.asrLanguageTitle),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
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
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: t.ink),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: t.space8),
            EnjoyLabeledField(
              label: l10n.subtitlesImportLanguageFieldLabel,
              child: TextField(
                controller: _controller,
                enabled: !_autoDetect,
                textCapitalization: TextCapitalization.none,
              ),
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
          onPressed: () {
            final language = _controller.text.trim();
            if (!_autoDetect && language.isEmpty) return;
            Navigator.pop(
              context,
              _autoDetect
                  ? const AsrLanguageSelection.autoDetect()
                  : AsrLanguageSelection.explicit(language),
            );
          },
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}
