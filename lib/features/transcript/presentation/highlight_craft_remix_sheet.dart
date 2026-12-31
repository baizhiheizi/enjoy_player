/// Lightweight inline Craft remix sheet for a transcript highlight.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/domain/craft/craft_entry.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_target_locale.dart';
import 'package:enjoy_player/features/craft/presentation/craft_failure_l10n.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/transcript/application/highlight_craft_remix_service.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/presentation/highlight_craft_remix_widgets.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final _log = logNamed('transcript.highlight_remix');

Future<void> showHighlightCraftRemixSheet({
  required BuildContext context,
  required String mediaId,
  required MediaHighlightItem item,
}) {
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetCtx) =>
        HighlightCraftRemixSheet(mediaId: mediaId, item: item),
  );
}

class HighlightCraftRemixSheet extends ConsumerStatefulWidget {
  const HighlightCraftRemixSheet({
    required this.mediaId,
    required this.item,
    super.key,
  });

  final String mediaId;
  final MediaHighlightItem item;

  @override
  ConsumerState<HighlightCraftRemixSheet> createState() =>
      _HighlightCraftRemixSheetState();
}

class _HighlightCraftRemixSheetState
    extends ConsumerState<HighlightCraftRemixSheet> {
  final TextEditingController _controller = TextEditingController();
  StreamSubscription<CraftStreamEvent>? _streamSub;
  StreamSubscription<bool>? _previewPlayingSub;
  RecordingPreviewPlayback? _previewPlayer;
  bool _startedPreview = false;
  bool _isStreaming = false;
  bool _isPlayingAudio = false;
  bool _isLoadingAudio = false;
  int _streamGen = 0;
  int _audioGen = 0;
  String? _errorMessage;
  CraftVariant _variant = CraftVariant.natural;
  String? _naturalText;
  String? _conciseText;
  String? _formalText;
  String? _tip;
  CraftEntryModel? _completedEntry;
  final Map<CraftVariant, String> _audioUrls = <CraftVariant, String>{};

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _streamGen++;
    _audioGen++;
    unawaited(_streamSub?.cancel());
    unawaited(_previewPlayingSub?.cancel());
    if (_startedPreview) {
      unawaited(_previewPlayer?.stop());
    }
    _controller
      ..removeListener(_onInputChanged)
      ..dispose();
    super.dispose();
  }

  String _textFor(CraftVariant variant) {
    final value = switch (variant) {
      CraftVariant.concise => _conciseText,
      CraftVariant.formal => _formalText,
      CraftVariant.natural => _naturalText,
    };
    if (value != null && value.isNotEmpty) return value;
    return _naturalText ?? '';
  }

  String? _audioUrlFor(CraftVariant variant) {
    final direct = _audioUrls[variant];
    if (direct != null && direct.isNotEmpty) return direct;
    final entry = _completedEntry;
    if (entry == null) return null;
    return entry
        .resolveAudioVariant(variant: variant, speed: kCraftNormalSpeed)
        ?.audioUrl;
  }

  void _insertPhrase() {
    final phrase = widget.item.reusableChunk?.trim();
    final seed = (phrase != null && phrase.isNotEmpty)
        ? phrase
        : widget.item.text;
    final current = _controller.text;
    final next = current.trim().isEmpty ? seed : '$current $seed';
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  Future<void> _copyActiveText(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: trimmed));
    if (!mounted) return;
    AppNotice.success(context, AppLocalizations.of(context)!.lookupCopySuccess);
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final text = _controller.text.trim();
    if (text.isEmpty || _isStreaming) return;
    final userId = ref.read(accountSessionCtrlProvider).userId;
    if (userId == null || userId.isEmpty) {
      setState(() => _errorMessage = l10n.remixSignInRequired);
      return;
    }

    await _stopAudio();
    final gen = ++_streamGen;
    await _streamSub?.cancel();
    _streamSub = null;
    if (!mounted || gen != _streamGen) return;

    final sessionLang = ref.read(playerControllerProvider)?.language;
    final prefs = ref.read(appPreferencesCtrlProvider).value;
    final targetLang = canonicalCraftTargetLocale(
      (sessionLang != null && sessionLang.trim().isNotEmpty)
          ? sessionLang.trim()
          : (prefs?.effectiveLearningLanguage ?? 'en'),
    );
    final nativeLang = prefs?.effectiveNativeLanguage;

    setState(() {
      _isStreaming = true;
      _errorMessage = null;
      _naturalText = null;
      _conciseText = null;
      _formalText = null;
      _tip = null;
      _completedEntry = null;
      _audioUrls.clear();
    });

    try {
      final stream = ref
          .read(highlightCraftRemixServiceProvider)
          .streamCraftText(
            text: text,
            targetLanguage: targetLang,
            nativeLanguage: nativeLang,
            contextChunk: widget.item.reusableChunk,
            contextRef: {
              'mediaId': widget.mediaId,
              'highlightId': widget.item.id,
              'startMs': widget.item.startMs,
              'endMs': widget.item.endMs,
            },
          );
      _streamSub = stream.listen(
        (event) => _handleEvent(event, gen, l10n),
        onError: (Object error, StackTrace st) {
          _log.warning('remix stream error: $error', error, st);
          if (!mounted || gen != _streamGen) return;
          setState(() {
            _isStreaming = false;
            _errorMessage = mapCraftFailure(
              error,
              isVoice: false,
            ).message(l10n);
          });
        },
        onDone: () {
          if (!mounted || gen != _streamGen) return;
          setState(() => _isStreaming = false);
        },
        cancelOnError: true,
      );
    } on Object catch (e, st) {
      _log.warning('remix start failed: $e', e, st);
      if (!mounted || gen != _streamGen) return;
      setState(() {
        _isStreaming = false;
        _errorMessage = mapCraftFailure(e, isVoice: false).message(l10n);
      });
    }
  }

  void _handleEvent(CraftStreamEvent event, int gen, AppLocalizations l10n) {
    if (!mounted || gen != _streamGen) return;
    switch (event) {
      case CraftRewriteDoneEvent():
        setState(() {
          _naturalText = event.naturalText;
          _conciseText = event.conciseText;
          _formalText = event.formalText;
          _tip = event.tip;
        });
      case CraftAudioReadyEvent():
        if (event.audioUrl.isNotEmpty) {
          setState(() {
            _audioUrls[event.variant] = event.audioUrl;
          });
        }
      case CraftDoneEvent():
        unawaited(_persistEntry(event.entry));
        setState(() {
          _completedEntry = event.entry;
          _naturalText = event.entry.naturalText;
          _conciseText = event.entry.conciseText;
          _formalText = event.entry.formalText;
          _tip = event.entry.tip;
          _isStreaming = false;
        });
      case CraftErrorEvent():
        setState(() {
          _isStreaming = false;
          _errorMessage = event.message.trim().isNotEmpty
              ? event.message
              : l10n.remixFailed;
        });
      case CraftEntryCreatedEvent():
      case CraftSourceEvent():
      case CraftLongTextHandoffEvent():
        break;
    }
  }

  Future<void> _persistEntry(CraftEntryModel entry) async {
    try {
      await ref.read(highlightCraftRemixServiceProvider).persistEntry(entry);
    } on Object catch (e) {
      _log.fine('remix persist skipped: $e');
    }
  }

  Future<void> _toggleAudio() async {
    if (_isPlayingAudio) {
      await _stopAudio();
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final url = _audioUrlFor(_variant);
    if (url == null || url.isEmpty) {
      AppNotice.warning(context, l10n.remixAudioUnavailable);
      return;
    }
    final gen = ++_audioGen;
    setState(() => _isLoadingAudio = true);
    try {
      final file = await ref.read(craftAudioCacheProvider).getOrDownload(url);
      if (!mounted || gen != _audioGen) return;
      final preview = _ensurePreviewPlayer();
      _startedPreview = true;
      await preview.play(file.path);
      if (!mounted || gen != _audioGen) {
        await preview.stop();
        return;
      }
      setState(() {
        _isLoadingAudio = false;
        _isPlayingAudio = true;
      });
    } on Object catch (e, st) {
      _log.warning('remix audio play failed: $e', e, st);
      if (!mounted || gen != _audioGen) return;
      setState(() {
        _isLoadingAudio = false;
        _isPlayingAudio = false;
      });
      AppNotice.error(context, l10n.remixAudioUnavailable);
    }
  }

  RecordingPreviewPlayback _ensurePreviewPlayer() {
    final existing = _previewPlayer;
    if (existing != null) return existing;
    final player = ref.read(recordingPreviewPlayerProvider);
    _previewPlayer = player;
    _previewPlayingSub = player.playing.listen((playing) {
      if (!mounted || !_startedPreview) return;
      if (_isPlayingAudio != playing) {
        setState(() => _isPlayingAudio = playing);
      }
    });
    return player;
  }

  Future<void> _stopAudio() async {
    _audioGen++;
    if (_startedPreview) {
      await _previewPlayer?.stop();
    }
    if (mounted && (_isPlayingAudio || _isLoadingAudio)) {
      setState(() {
        _isPlayingAudio = false;
        _isLoadingAudio = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final mediaQuery = MediaQuery.of(context);
    final compact = mediaQuery.size.width < t.breakpointCompact;
    final hasResult = _naturalText != null && _naturalText!.isNotEmpty;
    final activeText = _textFor(_variant);
    final hasAudio = _audioUrlFor(_variant)?.isNotEmpty ?? false;
    final hasInput = _controller.text.trim().isNotEmpty;
    final bottomInset = math.max(
      mediaQuery.viewInsets.bottom,
      mediaQuery.padding.bottom,
    );

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(t.radiusControl),
      borderSide: BorderSide(color: t.line),
    );

    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RemixSheetTitleHeader(
            compact: compact,
            title: l10n.remixSheetTitle,
            onClose: () => Navigator.of(context).pop(),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(t.space20, 0, t.space20, t.space20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RemixSourceQuoteBox(
                  item: widget.item,
                  onInsertPhrase: _insertPhrase,
                ),
                SizedBox(height: t.space12),
                TextField(
                  controller: _controller,
                  minLines: 2,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => unawaited(_submit()),
                  style: tt.bodyMedium?.copyWith(color: t.ink),
                  decoration: InputDecoration(
                    hintText: l10n.remixInputHint,
                    hintStyle: tt.bodyMedium?.copyWith(color: t.ink3),
                    filled: true,
                    fillColor: t.sunk,
                    border: fieldBorder,
                    enabledBorder: fieldBorder,
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(t.radiusControl),
                      borderSide: BorderSide(color: t.original, width: 1.5),
                    ),
                    suffixIcon: hasInput
                        ? EnjoyIconButton(
                            icon: EnjoyIcons.close,
                            variant: EnjoyButtonVariant.ghost,
                            size: compact ? 44 : 36,
                            tooltip: l10n.clipClearSelection,
                            onPressed: _controller.clear,
                          )
                        : null,
                  ),
                ),
                SizedBox(height: t.space12),
                Row(
                  children: [
                    const Spacer(),
                    EnjoyButton.brand(
                      size: EnjoyButtonSize.small,
                      onPressed: _isStreaming || !hasInput
                          ? null
                          : () => unawaited(_submit()),
                      child: _isStreaming
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Builder(
                                  builder: (ctx) => LoadingIcon(
                                    size: 14,
                                    strokeWidth: 2,
                                    color:
                                        IconTheme.of(ctx).color ?? Colors.white,
                                  ),
                                ),
                                SizedBox(width: t.space8),
                                Text(l10n.remixStreaming),
                              ],
                            )
                          : Text(l10n.remixSubmitAction),
                    ),
                  ],
                ),
                if (_errorMessage != null) ...[
                  SizedBox(height: t.space12),
                  Text(
                    _errorMessage!,
                    style: tt.bodySmall?.copyWith(color: t.danger),
                  ),
                ],
                if (hasResult) ...[
                  SizedBox(height: t.space16),
                  RemixResultSection(
                    selectedVariant: _variant,
                    activeText: activeText,
                    tip: _tip,
                    hasAudio: hasAudio,
                    isGeneratingAudio: _isStreaming && !hasAudio,
                    isLoadingAudio: _isLoadingAudio,
                    isPlayingAudio: _isPlayingAudio,
                    onSelectVariant: (variant) {
                      unawaited(_stopAudio());
                      setState(() => _variant = variant);
                    },
                    onToggleAudio: () => unawaited(_toggleAudio()),
                    onCopy: () => unawaited(_copyActiveText(activeText)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
