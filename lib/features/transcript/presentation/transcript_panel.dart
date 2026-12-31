/// Scrollable transcript with tap-to-seek and echo-aware highlighting.
library;

import 'dart:async';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/features/asr/presentation/asr_generation_launcher.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/library/presentation/import_failure_dialog.dart';
import 'package:enjoy_player/features/library/presentation/library_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

import 'package:enjoy_player/features/onboarding/application/practice_tip_trigger.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/transcript/application/ipa_overlay_settings.dart';
import 'package:enjoy_player/features/transcript/application/karaoke_highlight_settings.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:enjoy_player/data/db/video_row_for_media_provider.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/dictate_hint_pill.dart';
import 'package:enjoy_player/features/transcript/presentation/highlights_panel_view.dart';
import 'package:enjoy_player/features/transcript/presentation/import_subtitle_file.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_empty_state.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_embedded_extract.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_scrollable_list.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_typeface_scope.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:go_router/go_router.dart';

class TranscriptPanel extends ConsumerStatefulWidget {
  const TranscriptPanel({required this.mediaId, super.key});

  final String mediaId;

  @override
  ConsumerState<TranscriptPanel> createState() => _TranscriptPanelState();
}

class _TranscriptPanelState extends ConsumerState<TranscriptPanel> {
  String get mediaId => widget.mediaId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startTipsIfSettled());
  }

  /// One settled trigger attempt — the query-resolution / fetch-status gates
  /// and the practice context live in [PracticeTipTrigger].
  void _startTipsIfSettled() {
    if (!mounted) return;
    final lines = ref
        .read(transcriptLinesForMediaProvider(mediaId))
        .asData
        ?.value;
    final fetchState = ref.read(transcriptFetchStatusProvider(mediaId));
    final fetchBlocked =
        fetchState.status == TranscriptFetchStatus.loading ||
        fetchState.status == TranscriptFetchStatus.error;
    ref
        .read(practiceTipTriggerProvider)
        .startEmptyTranscriptIfSettled(
          mediaId: mediaId,
          routePath: GoRouterState.of(context).uri.path,
          hasTranscript: lines?.isNotEmpty,
          fetchBlocked: fetchBlocked,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    ref.listen(karaokeHighlightSettingsProvider, (_, _) {});
    ref.listen(ipaOverlaySettingsProvider, (_, _) {});
    final linesAsync = ref.watch(transcriptLinesForMediaProvider(mediaId));
    final fetchState = ref.watch(transcriptFetchStatusProvider(mediaId));

    final isYoutube = ref.watch(
      videoRowForMediaProvider(mediaId).select(
        (a) => a.maybeWhen(
          data: (row) => row?.provider == 'youtube',
          orElse: () => false,
        ),
      ),
    );
    final showLocalActions = !isYoutube;
    final dexieTargetType = ref.watch(
      playerControllerProvider.select((s) => s?.dexieTargetType),
    );
    final showExtractButton = dexieTargetType == 'Video' && showLocalActions;

    final signedIn = ref.watch(authIsSignedInProvider);

    ref.listen(transcriptLinesForMediaProvider(mediaId), (prev, next) {
      final lines = next.asData?.value;
      if (lines != null && lines.isNotEmpty) {
        ref
            .read(practiceTipTriggerProvider)
            .markTranscriptAvailable(mediaId: mediaId);
      } else if (lines != null && lines.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _startTipsIfSettled(),
        );
      }
    });

    return linesAsync.when(
      data: (lines) {
        if (lines.isEmpty) {
          if (fetchState.status == TranscriptFetchStatus.loading) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LoadingIcon(size: 28, strokeWidth: 2.5),
                  const SizedBox(height: 16),
                  Text(
                    l10n.transcriptFetchingSubtitles,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          }
          if (fetchState.status == TranscriptFetchStatus.error) {
            final isUnknownLanguage = ref.watch(
              videoRowForMediaProvider(mediaId).select(
                (a) => a.maybeWhen(
                  data: (row) =>
                      row != null && isUnknownMediaLanguageTag(row.language),
                  orElse: () => false,
                ),
              ),
            );
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      EnjoyIcons.error,
                      size: 40,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.transcriptErrorFriendlyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isYoutube
                          ? l10n.transcriptErrorYoutubeHint
                          : l10n.transcriptErrorFriendlyHint,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        EnjoyButton.tonal(
                          onPressed: () => ref
                              .read(
                                transcriptFetchCtrlProvider(mediaId).notifier,
                              )
                              .refreshFromCloud(signedIn: signedIn),
                          child: Text(l10n.retry),
                        ),
                        if (isYoutube && isUnknownLanguage)
                          EnjoyButton.secondary(
                            onPressed: () => unawaited(
                              editMediaLanguageForId(context, ref, mediaId),
                            ),
                            child: Text(l10n.mediaSetLanguageAction),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }
          return TranscriptEmptyState(
            onImport: () => _importSubtitleWithRecovery(context, ref, mediaId),
            onExtract: showExtractButton
                ? () => runEmbeddedSubtitleExtract(
                    context: context,
                    ref: ref,
                    mediaId: mediaId,
                  )
                : null,
            onGenerate: showLocalActions
                ? () => launchAsrGeneration(context, ref, mediaId: mediaId)
                : null,
            onFetchYoutube: isYoutube
                ? () => ref
                      .read(transcriptFetchCtrlProvider(mediaId).notifier)
                      .refreshFromCloud(signedIn: signedIn)
                : null,
            showImportButton: showLocalActions,
            showExtractButton: showExtractButton,
            showGenerateButton: showLocalActions,
            showFetchYoutubeButton: isYoutube,
          );
        }
        final blurMode = ref.watch(transcriptBlurModeProvider);
        final list = TranscriptTypefaceScope(
          child: TranscriptScrollableList(mediaId: mediaId, lines: lines),
        );
        if (blurMode) {
          return Stack(
            children: [
              list,
              const PositionedDirectional(
                top: 14,
                start: 16,
                end: 16,
                child: IgnorePointer(child: Center(child: DictateHintPill())),
              ),
            ],
          );
        }
        final highlightsOpen = ref.watch(
          mediaHighlightsCtrlProvider(mediaId).select((s) => s.isOpen),
        );
        final secondaryLines =
            ref
                .watch(secondaryTranscriptLinesForMediaProvider(mediaId))
                .value ??
            const <TranscriptLine>[];
        final t = EnjoyThemeTokens.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                t.space16,
                t.space8,
                t.space16,
                t.space4,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: EnjoyButton.ghost(
                  size: EnjoyButtonSize.small,
                  icon: highlightsOpen ? EnjoyIcons.list : EnjoyIcons.sparkle,
                  onPressed: () => ref
                      .read(mediaHighlightsCtrlProvider(mediaId).notifier)
                      .toggleOpen(
                        primaryLines: lines,
                        secondaryLines: secondaryLines,
                      ),
                  child: Text(
                    highlightsOpen
                        ? l10n.highlightsBackToTranscript
                        : l10n.highlightsToggleLabel,
                  ),
                ),
              ),
            ),
            Expanded(
              child: highlightsOpen
                  ? TranscriptTypefaceScope(
                      child: HighlightsPanelView(
                        mediaId: mediaId,
                        lines: lines,
                      ),
                    )
                  : list,
            ),
          ],
        );
      },
      loading: () => const SkeletonTranscript(),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.transcriptErrorFriendlyTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.transcriptErrorFriendlyHint,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _importSubtitleWithRecovery(
  BuildContext context,
  WidgetRef ref,
  String mediaId,
) async {
  try {
    await pickAndImportSubtitleFile(context, ref, mediaId);
  } on Object {
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final action = await showImportFailureDialog(
      context,
      message: l10n.transcriptErrorFriendlyHint,
    );
    if (!context.mounted) return;
    switch (action) {
      case ImportFailureAction.retry:
      case ImportFailureAction.chooseSubtitle:
        await _importSubtitleWithRecovery(context, ref, mediaId);
      case ImportFailureAction.trySample:
        context.go('/?sample=1');
      case null:
        break;
    }
  }
}
