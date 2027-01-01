/// Full-height adaptive text composer sheet/dialog for typing, pasting, or dictating in Craft.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_text_composer_footer.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();
final _log = logNamed('craft.composer');

Future<String?> showCraftTextComposerSheet({
  required BuildContext context,
  required String initialText,
  required List<String> inspirationPrompts,
  int maxVoiceDurationSeconds = craftCaptureLimitSeconds,
}) {
  final asSheet =
      MediaQuery.sizeOf(context).width <
      EnjoyThemeTokens.of(context).breakpointCompact;
  return showEnjoyAdaptiveSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CraftTextComposerSheetBody(
      initialText: initialText,
      inspirationPrompts: inspirationPrompts,
      maxVoiceDurationSeconds: maxVoiceDurationSeconds,
      asSheet: asSheet,
    ),
  );
}

class _CraftTextComposerSheetBody extends ConsumerStatefulWidget {
  const _CraftTextComposerSheetBody({
    required this.initialText,
    required this.inspirationPrompts,
    required this.maxVoiceDurationSeconds,
    required this.asSheet,
  });

  final String initialText;
  final List<String> inspirationPrompts;
  final int maxVoiceDurationSeconds;
  final bool asSheet;

  @override
  ConsumerState<_CraftTextComposerSheetBody> createState() =>
      _CraftTextComposerSheetBodyState();
}

class _CraftTextComposerSheetBodyState
    extends ConsumerState<_CraftTextComposerSheetBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );
  final ValueNotifier<int> _dictationSeconds = ValueNotifier<int>(0);
  MicCaptureSession? _mic;
  Timer? _capTimer;
  Timer? _elapsedTimer;
  DateTime? _dictationStartedAt;
  bool _isStarting = false;
  bool _isRecording = false;
  bool _isPreparing = false;
  String? _dictationError;
  CraftFailure? _dictationFailure;
  int _dictationGen = 0;

  int get _dictationCapSeconds => math.min(
    math.max(1, widget.maxVoiceDurationSeconds),
    craftCaptureLimitSeconds,
  );

  @override
  void dispose() {
    _dictationGen++;
    _stopTimers();
    final mic = _mic;
    _mic = null;
    if (mic != null) {
      unawaited(mic.cancel().then((_) => mic.dispose()));
    }
    _dictationSeconds.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _stopTimers() {
    _capTimer?.cancel();
    _capTimer = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _dictationStartedAt = null;
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text;
    if (pasted == null || pasted.isEmpty || !mounted) return;
    final value = _controller.value;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : value.text.length;
    final end = selection.isValid ? selection.end : value.text.length;
    final nextText = value.text.replaceRange(start, end, pasted);
    _controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + pasted.length),
    );
  }

  void _fillPrompt(String prompt) {
    _controller.text = prompt;
    _controller.selection = TextSelection.collapsed(offset: prompt.length);
  }

  Future<Directory> _captureDir() async {
    final tmp = await getTemporaryDirectory();
    final dir = Directory(p.join(tmp.path, 'craft_captures'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _cancelDictation() async {
    if (!_isStarting && !_isRecording) return;
    _dictationGen++;
    _stopTimers();
    _dictationSeconds.value = 0;
    final mic = _mic;
    _mic = null;
    setState(() {
      _isStarting = false;
      _isRecording = false;
      _dictationError = null;
      _dictationFailure = null;
    });
    if (mic != null) {
      await mic.cancel();
      await mic.dispose();
    }
  }

  Future<void> _toggleDictation() async {
    if (_isPreparing) return;
    final l10n = AppLocalizations.of(context)!;
    if (_isRecording) {
      await _stopAndTranscribe();
      return;
    }
    if (_isStarting) {
      await _cancelDictation();
      return;
    }
    final gen = ++_dictationGen;
    setState(() {
      _dictationError = null;
      _dictationFailure = null;
      _isStarting = true;
    });
    await ref.read(craftEntriesControllerProvider.notifier).stopAllPlayback();
    if (!mounted || gen != _dictationGen) return;
    final mic = ref.read(micCaptureSessionFactoryProvider)();
    _mic = mic;
    try {
      final dir = await _captureDir();
      if (!mounted || gen != _dictationGen) {
        if (identical(_mic, mic)) _mic = null;
        await mic.dispose();
        return;
      }
      final device = ref
          .read(recordingInputDeviceCtrlProvider)
          .value
          ?.selectedDevice;
      await mic.start(
        directory: dir,
        filename: 'craft_composer_${_uuid.v4()}.wav',
        device: device,
        config: buildCraftMicRecordConfig(device),
      );
      if (!mounted || gen != _dictationGen) {
        if (identical(_mic, mic)) _mic = null;
        await mic.cancel();
        await mic.dispose();
        return;
      }
      final capSeconds = _dictationCapSeconds;
      _stopTimers();
      _dictationStartedAt = DateTime.now();
      _dictationSeconds.value = 0;
      _elapsedTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        final started = _dictationStartedAt;
        if (!mounted || started == null) return;
        final secs = DateTime.now()
            .difference(started)
            .inSeconds
            .clamp(0, capSeconds);
        if (_dictationSeconds.value != secs) _dictationSeconds.value = secs;
      });
      _capTimer = Timer(Duration(seconds: capSeconds), () {
        if (mounted && _isRecording) {
          unawaited(_stopAndTranscribe());
        }
      });
      setState(() {
        _isStarting = false;
        _isRecording = true;
      });
    } on Object {
      if (identical(_mic, mic)) _mic = null;
      await mic.dispose();
      if (!mounted || gen != _dictationGen) return;
      setState(() {
        _isStarting = false;
        _isRecording = false;
        _dictationError = l10n.craftComposerDictationFailed;
      });
    }
  }

  Future<void> _stopAndTranscribe() async {
    final l10n = AppLocalizations.of(context)!;
    final gen = ++_dictationGen;
    _stopTimers();
    _dictationSeconds.value = 0;
    final mic = _mic;
    _mic = null;
    setState(() {
      _isStarting = false;
      _isRecording = false;
      _isPreparing = true;
      _dictationError = null;
      _dictationFailure = null;
    });
    if (mic == null) {
      if (mounted) setState(() => _isPreparing = false);
      return;
    }
    try {
      final path = await mic.stop();
      await mic.dispose();
      if (!mounted || gen != _dictationGen || path == null || path.isEmpty) {
        if (path != null && path.isNotEmpty) {
          await deleteFileIfExists(path, log: _log);
        }
        if (mounted && gen == _dictationGen) {
          setState(() => _isPreparing = false);
        }
        return;
      }
      final result = await ref
          .read(craftEntriesControllerProvider.notifier)
          .dictateComposerAudio(path);
      if (!mounted || gen != _dictationGen) return;
      if (result.failure != null) {
        setState(() => _dictationFailure = result.failure);
      } else if (result.text != null && result.text!.isNotEmpty) {
        final existing = _controller.text;
        final next = existing.trim().isEmpty
            ? result.text!
            : '${existing.trimRight()}\n${result.text!}';
        _controller.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    } on Object {
      await mic.dispose();
      if (!mounted || gen != _dictationGen) return;
      setState(() => _dictationError = l10n.craftComposerDictationFailed);
    } finally {
      if (mounted && gen == _dictationGen) {
        setState(() => _isPreparing = false);
      }
    }
  }

  void _submit() {
    if (_isStarting || _isRecording || _isPreparing) return;
    final trimmed = _controller.text.trim();
    if (!meetsCraftMinTextLength(trimmed)) return;
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottomPadding = widget.asSheet && viewInsetsBottom == 0
        ? MediaQuery.paddingOf(context).bottom
        : 0.0;
    final isDictating = _isStarting || _isRecording;

    final textField = Expanded(
      child: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        style: tt.bodyLarge?.copyWith(color: t.ink, height: 1.55),
        decoration: InputDecoration(
          hintText: l10n.craftComposerPlaceholder,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );

    final availableHeight = screenHeight - viewInsetsBottom;
    final sheetHeight = widget.asSheet
        ? (viewInsetsBottom > 0
              ? math.min(availableHeight * 0.92, 480.0)
              : math.min(availableHeight * 0.58, 520.0))
        : math.min(440.0, screenHeight * 0.68);

    return Padding(
      padding: EdgeInsets.only(bottom: widget.asSheet ? viewInsetsBottom : 0),
      child: SizedBox(
        height: sheetHeight,
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          child: textField,
          builder: (context, value, fieldChild) {
            final text = value.text;
            final canSubmit =
                !isDictating && !_isPreparing && meetsCraftMinTextLength(text);
            final isLong = isCraftLongText(text);
            final charCount = normalizeCraftText(text).length;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.asSheet) const PaddedSheetDragHandle(),
                Container(
                  height: widget.asSheet ? 48 : 56,
                  padding: EdgeInsets.symmetric(horizontal: t.space12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: t.line)),
                  ),
                  child: NavigationToolbar(
                    middleSpacing: t.space8,
                    leading: Align(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: 1,
                      child: EnjoyButton.ghost(
                        size: EnjoyButtonSize.small,
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(
                          MaterialLocalizations.of(context).cancelButtonLabel,
                        ),
                      ),
                    ),
                    middle: Text(
                      l10n.craftComposerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: tt.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                    trailing: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      widthFactor: 1,
                      child: EnjoyButton.brand(
                        key: const ValueKey('craft-composer-send'),
                        size: EnjoyButtonSize.small,
                        onPressed: canSubmit ? _submit : null,
                        child: Text(l10n.craftSendAction),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(t.space16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        fieldChild!,
                        CraftComposerDictationNotices(
                          error: _dictationError,
                          failure: _dictationFailure,
                          isDictating: isDictating,
                          isPreparing: _isPreparing,
                          elapsedSeconds: _dictationSeconds,
                          maxSeconds: _dictationCapSeconds,
                          onCancelDictation: () =>
                              unawaited(_cancelDictation()),
                        ),
                        if (text.trim().isEmpty &&
                            widget.inspirationPrompts.isNotEmpty) ...[
                          SizedBox(height: t.space12),
                          SingleChildScrollView(
                            key: const ValueKey('craft-composer-prompts'),
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (
                                  var i = 0;
                                  i < widget.inspirationPrompts.length;
                                  i++
                                ) ...[
                                  if (i > 0) SizedBox(width: t.space8),
                                  EnjoyPressable(
                                    onTap: () => _fillPrompt(
                                      widget.inspirationPrompts[i],
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      t.radiusFull,
                                    ),
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: t.space12,
                                        vertical: 6,
                                      ),
                                      decoration: ShapeDecoration(
                                        color: t.sunk.withValues(alpha: 0.7),
                                        shape: const StadiumBorder(),
                                      ),
                                      child: Text(
                                        widget.inspirationPrompts[i],
                                        maxLines: 1,
                                        style: tt.bodySmall?.copyWith(
                                          color: t.ink2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                CraftComposerFooter(
                  isLong: isLong,
                  charCount: charCount,
                  isDictating: isDictating,
                  isPreparing: _isPreparing,
                  bottomPadding: bottomPadding,
                  onPaste: () => unawaited(_pasteFromClipboard()),
                  onToggleDictation: () => unawaited(_toggleDictation()),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
