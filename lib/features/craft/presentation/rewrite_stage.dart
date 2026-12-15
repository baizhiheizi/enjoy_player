/// Rewrite stage: editable native transcript + editable target text +
/// style/voice + actions.
///
/// Learners can correct STT mistakes in "Your words", then re-translate
/// before generating audio. Target text remains editable for final polish.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/craft/application/craft_controller.dart';
import 'package:enjoy_player/features/craft/domain/azure_voice.dart';
import 'package:enjoy_player/features/craft/domain/craft_job_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/presentation/style_picker.dart';
import 'package:enjoy_player/features/craft/presentation/voice_picker.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_card.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_loading_view.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_synced_text_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

part 'rewrite_stage_cards.dart';

/// Rewrite stage for the Express flow.
class RewriteStage extends ConsumerStatefulWidget {
  const RewriteStage({super.key});

  @override
  ConsumerState<RewriteStage> createState() => _RewriteStageState();
}

class _RewriteStageState extends ConsumerState<RewriteStage> {
  late final CraftSyncedTextController _target;
  late final CraftSyncedTextController _native;
  bool _controllersInitialized = false;

  @override
  void dispose() {
    if (_controllersInitialized) {
      _target.dispose();
      _native.dispose();
    }
    super.dispose();
  }

  void _ensureControllers(CraftJobState state) {
    if (_controllersInitialized) return;
    _target = CraftSyncedTextController(state.translatedText ?? '');
    _native = CraftSyncedTextController(state.rawTranscript ?? '');
    _controllersInitialized = true;
  }

  void _seedVoiceIfNeeded(CraftJobState state) {
    if (state.selectedVoice != null) return;
    final defaultVoice = defaultVoiceForLanguage(
      state.targetLanguage.split('-').first.toLowerCase(),
    );
    if (defaultVoice == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = ref.read(craftControllerProvider);
      if (current.selectedVoice == null) {
        ref
            .read(craftControllerProvider.notifier)
            .setSelectedVoice(
              defaultVoice.id,
              forLanguage: current.targetLanguage,
            );
      }
    });
  }

  void _flushNativeToController() {
    if (!_controllersInitialized) return;
    ref
        .read(craftControllerProvider.notifier)
        .setRawTranscript(_native.controller.text);
  }

  Future<void> _regenerate() async {
    _target.focusNode.unfocus();
    _flushNativeToController();
    await ref.read(craftControllerProvider.notifier).regenerate();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(craftControllerProvider);
    final theme = Theme.of(context);
    final t = EnjoyThemeTokens.of(context);

    _ensureControllers(state);

    _target.sync(state.translatedText ?? '');
    _native.sync(state.rawTranscript ?? '');

    if (state.isTranslating && !state.hasTranslation) {
      return CraftLoadingView(message: l10n.craftLoadingRewriting);
    }

    if (state.failure != null) {
      return CraftFailureCard(
        failure: state.failure!,
        l10n: l10n,
        onRetry: () => unawaited(_regenerate()),
      );
    }

    _seedVoiceIfNeeded(state);

    final targetBase = state.targetLanguage.split('-').first.toUpperCase();
    final raw = state.rawTranscript;
    final hasRaw = raw != null && raw.isNotEmpty;
    final isRetranslating = state.isTranslating && state.hasTranslation;
    final canRegenerate =
        hasRaw && meetsCraftMinTextLength(raw) && !state.isBusy;
    final showReTranslate =
        hasRaw && state.isRawTranscriptDirty && !isRetranslating;

    return ListView(
      padding: EdgeInsets.fromLTRB(t.space4, t.space4, t.space4, t.space32),
      children: [
        if (hasRaw) ...[
          _NativeTextCard(
            controller: _native.controller,
            focusNode: _native.focusNode,
            l10n: l10n,
            theme: theme,
            enabled: !state.isBusy,
            showReTranslate: showReTranslate,
            isRetranslating: isRetranslating,
            onChanged: (v) =>
                ref.read(craftControllerProvider.notifier).setRawTranscript(v),
            onReTranslate: canRegenerate
                ? () => unawaited(_regenerate())
                : null,
          ),
          SizedBox(height: t.space16),
        ],
        _TargetTextCard(
          controller: _target.controller,
          focusNode: _target.focusNode,
          targetLabel: l10n.craftRewriteTargetLabel,
          targetBase: targetBase,
          theme: theme,
          enabled: !state.isBusy,
          onChanged: (v) =>
              ref.read(craftControllerProvider.notifier).setTranslatedText(v),
        ),
        SizedBox(height: t.space16),
        EnjoyCard(
          elevated: false,
          padding: EdgeInsets.symmetric(
            horizontal: t.space16,
            vertical: t.space12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StylePicker(
                value: state.style,
                onChanged: (s) {
                  if (state.isBusy) return;
                  ref.read(craftControllerProvider.notifier).setStyle(s);
                },
              ),
              Padding(
                padding: EdgeInsets.symmetric(vertical: t.space8),
                child: Divider(height: 1, thickness: 1, color: t.line),
              ),
              VoicePicker(
                language: state.targetLanguage,
                selectedVoice: state.selectedVoice,
                onChanged: (voice) {
                  if (state.isBusy) return;
                  ref
                      .read(craftControllerProvider.notifier)
                      .setSelectedVoice(
                        voice,
                        forLanguage: state.targetLanguage,
                      );
                },
              ),
            ],
          ),
        ),
        SizedBox(height: t.space24),
        _ActionButtons(
          state: state,
          l10n: l10n,
          isRetranslating: isRetranslating,
          onReRecord: state.isBusy
              ? null
              : () => ref
                    .read(craftControllerProvider.notifier)
                    .resetForNextCapture(),
          onRegenerate: canRegenerate ? () => unawaited(_regenerate()) : null,
          onGenerateAudio:
              !state.isBusy &&
                  state.translatedText != null &&
                  state.translatedText!.trim().isNotEmpty
              ? () => ref.read(craftControllerProvider.notifier).generateAudio()
              : null,
        ),
      ],
    );
  }
}
