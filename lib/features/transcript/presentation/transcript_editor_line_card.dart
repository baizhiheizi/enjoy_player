/// Editable cue card and draft state for [TranscriptEditorScreen].
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

final _timingSecondsPattern = RegExp(r'^\d*\.?\d*$');

final _timingInputFormatters = [
  TextInputFormatter.withFunction(
    (oldValue, newValue) =>
        _timingSecondsPattern.hasMatch(newValue.text) ? newValue : oldValue,
  ),
];

class TranscriptEditorCueDraft {
  TranscriptEditorCueDraft({
    required this.line,
    required this.text,
    required this.start,
    required this.duration,
  });

  final TranscriptLine line;
  String text;
  String start;
  String duration;
  String? startError;
  String? durationError;
}

class TranscriptEditorLineCard extends StatefulWidget {
  const TranscriptEditorLineCard({
    required this.draft,
    required this.index,
    required this.saving,
    required this.onChanged,
    super.key,
  });

  final TranscriptEditorCueDraft draft;
  final int index;
  final bool saving;
  final VoidCallback onChanged;

  @override
  State<TranscriptEditorLineCard> createState() =>
      _TranscriptEditorLineCardState();
}

class _TranscriptEditorLineCardState extends State<TranscriptEditorLineCard> {
  late final TextEditingController _textController;
  late final TextEditingController _startController;
  late final TextEditingController _durationController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.draft.text)
      ..addListener(_onTextChanged);
    _startController = TextEditingController(text: widget.draft.start)
      ..addListener(_onStartChanged);
    _durationController = TextEditingController(text: widget.draft.duration)
      ..addListener(_onDurationChanged);
  }

  @override
  void didUpdateWidget(TranscriptEditorLineCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.draft, widget.draft)) {
      _syncController(_textController, widget.draft.text);
      _syncController(_startController, widget.draft.start);
      _syncController(_durationController, widget.draft.duration);
    }
  }

  void _syncController(TextEditingController controller, String value) {
    if (controller.text != value) {
      controller.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  void _onTextChanged() {
    final text = _textController.text;
    if (widget.draft.text == text) return;
    widget.draft.text = text;
    widget.onChanged();
  }

  void _onStartChanged() {
    final text = _startController.text;
    if (widget.draft.start == text) return;
    widget.draft.start = text;
    if (widget.draft.startError != null) {
      setState(() => widget.draft.startError = null);
    }
    widget.onChanged();
  }

  void _onDurationChanged() {
    final text = _durationController.text;
    if (widget.draft.duration == text) return;
    widget.draft.duration = text;
    if (widget.draft.durationError != null) {
      setState(() => widget.draft.durationError = null);
    }
    widget.onChanged();
  }

  @override
  void dispose() {
    _textController.dispose();
    _startController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final index = widget.index;
    final saving = widget.saving;
    final hasError =
        widget.draft.startError != null || widget.draft.durationError != null;
    final timingStyle = enjoyMonoStyle(context, size: 14, color: t.ink);
    final suffixStyle = enjoyMonoStyle(context, size: 13, color: t.ink3);

    return Container(
      margin: EdgeInsets.only(bottom: t.space12),
      padding: EdgeInsets.all(t.space16),
      decoration: ShapeDecoration(
        color: t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusLg),
          side: BorderSide(color: hasError ? t.danger : t.line),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.transcriptEditorLineLabel(index),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: hasError ? t.danger : t.ink3,
            ),
          ),
          SizedBox(height: t.space8),
          TextFormField(
            key: ValueKey('transcript-editor-text-$index'),
            controller: _textController,
            enabled: !saving,
            minLines: 1,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
          ),
          SizedBox(height: t.space12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  key: ValueKey('transcript-editor-start-$index'),
                  controller: _startController,
                  enabled: !saving,
                  style: timingStyle,
                  decoration: InputDecoration(
                    labelText: l10n.transcriptEditorFieldStart,
                    suffixText: 's',
                    suffixStyle: suffixStyle,
                    errorText: widget.draft.startError,
                    errorMaxLines: 2,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: _timingInputFormatters,
                ),
              ),
              SizedBox(width: t.space12),
              Expanded(
                child: TextFormField(
                  key: ValueKey('transcript-editor-duration-$index'),
                  controller: _durationController,
                  enabled: !saving,
                  style: timingStyle,
                  decoration: InputDecoration(
                    labelText: l10n.transcriptEditorFieldDuration,
                    suffixText: 's',
                    suffixStyle: suffixStyle,
                    errorText: widget.draft.durationError,
                    errorMaxLines: 2,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: _timingInputFormatters,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
