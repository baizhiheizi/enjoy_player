import 'dart:async';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/dictation/application/dictation_providers.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_diff.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

part 'dictation_panel_views.dart';

class DictationPanel extends StatefulWidget {
  const DictationPanel({
    super.key,
    required this.state,
    required this.controller,
    required this.onNextLine,
    required this.onRecordToggle,
  });

  final DictationSessionState state;
  final DictationSessionCtrl controller;
  final VoidCallback onNextLine;
  final VoidCallback onRecordToggle;

  @override
  State<DictationPanel> createState() => _DictationPanelState();
}

class _DictationPanelState extends State<DictationPanel> {
  late final TextEditingController _textEditingController;
  late final FocusNode _textFocusNode;
  late int _totalWordCount;

  @override
  void initState() {
    super.initState();
    _textEditingController = TextEditingController(
      text: widget.state.textDraft,
    );
    _textFocusNode = FocusNode(onKeyEvent: _handleTextKeyEvent);
    _totalWordCount = countDictationWords(
      widget.controller.scope().referenceText,
    );
  }

  KeyEventResult _handleTextKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.enter) {
      if (HardwareKeyboard.instance.isShiftPressed) {
        return KeyEventResult.ignored;
      }
      if (_textEditingController.value.composing.isValid) {
        return KeyEventResult.ignored;
      }
      if (widget.state.textDraft.trim().isNotEmpty) {
        unawaited(widget.controller.checkTextAnswer());
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void didUpdateWidget(DictationPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller.scope().referenceText !=
        widget.controller.scope().referenceText) {
      _totalWordCount = countDictationWords(
        widget.controller.scope().referenceText,
      );
    }
    if (oldWidget.state.textDraft != widget.state.textDraft &&
        _textEditingController.text != widget.state.textDraft) {
      _textEditingController.text = widget.state.textDraft;
    }
  }

  @override
  void dispose() {
    _textFocusNode.dispose();
    _textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isChecked = widget.state.status == DictationAttemptStatus.checked;
    final mediaInset = MediaQuery.viewInsetsOf(context).bottom;
    final viewInset = View.maybeOf(context)?.viewInsets.bottom ?? 0;
    final keyboardOpen = mediaInset > 0 || viewInset > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isChecked) ...[
          Padding(
            padding: EdgeInsets.only(bottom: keyboardOpen ? 8 : 12),
            child: Row(
              children: [
                Flexible(
                  child: EnjoySegmentedControl<DictationInputMode>(
                    compact: keyboardOpen,
                    value: widget.state.mode,
                    onChanged: (mode) => widget.controller.setInputMode(mode),
                    segments: [
                      EnjoySegment(
                        value: DictationInputMode.voice,
                        label: l10n?.playerDictationVoiceMode ?? 'Voice',
                      ),
                      EnjoySegment(
                        value: DictationInputMode.text,
                        label: l10n?.playerDictationTextMode ?? 'Text',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (widget.state.mode == DictationInputMode.voice)
            _DictationVoiceView(
              state: widget.state,
              onRetryTranscription: () =>
                  widget.controller.retryVoiceTranscription(),
              onRecordToggle: widget.onRecordToggle,
            )
          else
            _DictationTextView(
              textDraft: widget.state.textDraft,
              totalWordCount: _totalWordCount,
              textEditingController: _textEditingController,
              textFocusNode: _textFocusNode,
              keyboardOpen: keyboardOpen,
              onChanged: (val) => widget.controller.updateTextDraft(val),
              onCheckAnswer: () => widget.controller.checkTextAnswer(),
            ),
        ] else
          _DictationCheckedSummary(
            diff: widget.state.activeDiff,
            onTryAgain: () => widget.controller.tryAgain(),
            onNextLine: widget.onNextLine,
          ),
      ],
    );
  }
}
