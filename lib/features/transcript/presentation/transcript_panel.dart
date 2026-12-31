/// Scrollable transcript with tap-to-seek and echo-aware highlighting.
library;

import 'dart:async';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/data/db/video_row_for_media_provider.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/asr/presentation/asr_generation_launcher.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/library/presentation/import_failure_dialog.dart';
import 'package:enjoy_player/features/library/presentation/library_actions.dart';
import 'package:enjoy_player/features/onboarding/application/practice_tip_trigger.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_lens_provider.dart';
import 'package:enjoy_player/features/player/domain/player_lens.dart';
import 'package:enjoy_player/features/transcript/application/ipa_overlay_settings.dart';
import 'package:enjoy_player/features/transcript/application/karaoke_highlight_settings.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:enjoy_player/features/transcript/presentation/dictate_hint_pill.dart';
import 'package:enjoy_player/features/transcript/presentation/highlights_panel_view.dart';
import 'package:enjoy_player/features/transcript/presentation/import_subtitle_file.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_embedded_extract.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_empty_state.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_panel_header.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_scrollable_list.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_typeface_scope.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class TranscriptPanel extends ConsumerStatefulWidget {
  const TranscriptPanel({required this.mediaId, super.key});

  final String mediaId;

  @override
  ConsumerState<TranscriptPanel> createState() => _TranscriptPanelState();
}

class _TranscriptPanelState extends ConsumerState<TranscriptPanel> {
  String get mediaId => widget.mediaId;
  bool _clipSelectMode = false;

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

  void _exitHighlightsAndClipMode() {
    final ctrl = ref.read(mediaHighlightsCtrlProvider(mediaId).notifier);
    ctrl.close();
    if (_clipSelectMode) {
      ctrl.clearSelection();
      setState(() => _clipSelectMode = false);
    }
  }

  void _toggleClipSelectMode() {
    final next = !_clipSelectMode;
    setState(() => _clipSelectMode = next);
    if (!next) {
      ref.read(mediaHighlightsCtrlProvider(mediaId).notifier).clearSelection();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    ref.listen(karaokeHighlightSettingsProvider, (_, _) {});
    ref.listen(ipaOverlaySettingsProvider, (_, _) {});
    ref.listen(playerLensProvider, (_, next) {
      if (next != PlayerLens.listen) _exitHighlightsAndClipMode();
    });
    ref.listen(echoModeProvider.select((e) => e.active), (_, active) {
      if (active) _exitHighlightsAndClipMode();
    });
    ref.listen(transcriptBlurModeProvider, (_, blurred) {
      if (blurred) _exitHighlightsAndClipMode();
    });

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
        final echoActive = ref.watch(echoModeProvider.select((e) => e.active));
        final list = TranscriptTypefaceScope(
          child: TranscriptScrollableList(mediaId: mediaId, lines: lines),
        );

        if (blurMode) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Center(child: DictateHintPill()),
              ),
              Expanded(child: TranscriptBottomFadeScrimHost(child: list)),
            ],
          );
        }

        if (echoActive) {
          return TranscriptBottomFadeScrimHost(child: list);
        }

        final highlightsOpen = ref.watch(
          mediaHighlightsCtrlProvider(mediaId).select((s) => s.isOpen),
        );
        final hasClipSelection =
            !isYoutube &&
            ref.watch(
              mediaHighlightsCtrlProvider(mediaId)
                  .select((s) => s.selectedIds.isNotEmpty),
            );
        final secondaryLines =
            ref
                .watch(secondaryTranscriptLinesForMediaProvider(mediaId))
                .value ??
            const <TranscriptLine>[];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TranscriptListenHeaderBar(
              mediaId: mediaId,
              totalLines: lines.length,
              highlightsOpen: highlightsOpen,
              canSaveClip: !isYoutube,
              clipSelectMode: _clipSelectMode,
              onHighlightsOpenChanged: (nextOpen) {
                if (nextOpen == highlightsOpen) return;
                if (!nextOpen && _clipSelectMode) {
                  setState(() => _clipSelectMode = false);
                  ref
                      .read(mediaHighlightsCtrlProvider(mediaId).notifier)
                      .clearSelection();
                }
                ref
                    .read(mediaHighlightsCtrlProvider(mediaId).notifier)
                    .toggleOpen(
                      primaryLines: lines,
                      secondaryLines: secondaryLines,
                    );
              },
              onToggleClipSelectMode: _toggleClipSelectMode,
            ),
            Expanded(
              child: TranscriptBottomFadeScrimHost(
                showScrim: !(highlightsOpen && hasClipSelection),
                child: highlightsOpen
                    ? TranscriptTypefaceScope(
                        child: HighlightsPanelView(
                          mediaId: mediaId,
                          lines: lines,
                          canSaveClip: !isYoutube,
                          clipSelectMode: _clipSelectMode,
                          onExitClipSelectMode: () {
                            if (_clipSelectMode) {
                              setState(() => _clipSelectMode = false);
                            }
                          },
                          showHeader: false,
                        ),
                      )
                    : list,
              ),
            ),
          ],
        );
      },
      loading: () => const SkeletonTranscript(),
      error: (e, _) => ErrorState(
        message: l10n.transcriptErrorFriendlyTitle,
        onRetry: () => ref.invalidate(transcriptLinesForMediaProvider(mediaId)),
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
