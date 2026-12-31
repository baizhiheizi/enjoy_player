/// Duet player dock (ADR-0093) — a solid paper bar under the player: the
/// sentence ruler row over a controls row, in Listen / Echo / Recording
/// variants.
library;

import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/onboarding/application/practice_tip_trigger.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/application/player_state_providers.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_echo_controls.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_listen_controls.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_recording_controls.dart';
import 'package:enjoy_player/features/player/presentation/widgets/transport/sentence_ruler.dart';
import 'package:enjoy_player/features/player/presentation/widgets/transport/transport_playback_rate_sheet.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/echo_practice_notice_presenter.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _DockVariant { listen, echo, recording }

/// The Duet dock. Mounted by [RootShell] on `/player/:id` while a session is
/// active.
class PlayerDock extends ConsumerStatefulWidget {
  const PlayerDock({required this.chrome, super.key});

  final PlaybackChrome chrome;

  @override
  ConsumerState<PlayerDock> createState() => _PlayerDockState();
}

class _PlayerDockState extends ConsumerState<PlayerDock> {
  late final TransportPracticeTips _practiceTips;

  @override
  void initState() {
    super.initState();
    _practiceTips = ref.read(practiceTipTriggerProvider).transportBar();
  }

  void _openPlaybackRateSheet() {
    unawaited(showPlaybackRateSheet(context: context, ref: ref));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    ref.listen<({int seq, EchoPracticeNotice notice})?>(
      echoPracticeSessionProvider.select((s) => s.feedback),
      (prev, next) {
        if (next == null || next.seq == prev?.seq) return;
        if (!ref
            .read(echoPracticeSessionProvider.notifier)
            .consumeFeedback(next.seq)) {
          return;
        }
        showEchoPracticeNotice(context, l10n, next.notice);
      },
    );

    final t = EnjoyThemeTokens.of(context);
    final chrome = widget.chrome;
    final echoActive = ref.watch(echoModeProvider.select((e) => e.active));
    final recording = ref.watch(
      echoPracticeSessionProvider.select((s) => s.isRecordingActive),
    );
    final playing = ref.watch(
      playerIsPlayingProvider.select((a) => a.value ?? false),
    );
    final buffering = ref.watch(
      playerIsBufferingProvider.select((a) => a.value ?? false),
    );
    final hasLines = ref.watch(
      transcriptHasLinesForMediaProvider(chrome.mediaId)
          .select((a) => a.value ?? false),
    );
    final highlightNav = ref.watch(
      mediaHighlightsCtrlProvider(chrome.mediaId).select(
        (s) => s.isFilterActive
            ? (atFirst: s.atFirstGroup, atLast: s.atLastGroup)
            : null,
      ),
    );
    final prevEnabled = !(highlightNav?.atFirst ?? false);
    final nextEnabled = !(highlightNav?.atLast ?? false);
    final playbackRate = ref.watch(
      playerPreferencesCtrlProvider.select((p) => p.playbackRate),
    );

    final routePath = GoRouterState.of(context).uri.path;
    if (hasLines && chrome.mediaId.isNotEmpty) {
      _practiceTips.schedule(
        routePath: routePath,
        mediaId: chrome.mediaId,
        echoActive: echoActive,
      );
    }

    final interactions = ref.read(playerInteractionsProvider);
    final showFullscreen = isDesktop && chrome.mediaType == 'video';

    final phoneChrome = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    return Container(
      decoration: BoxDecoration(
        color: t.paper,
        border: phoneChrome ? null : Border(top: BorderSide(color: t.line)),
      ),
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final phone = constraints.maxWidth < t.breakpointCompact;
            final showLineMeta = constraints.maxWidth >= 980;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: phone
                      ? const EdgeInsets.symmetric(horizontal: 16)
                      : const EdgeInsets.symmetric(horizontal: 20),
                  child: RepaintBoundary(
                    child: SentenceRuler(
                      chrome: chrome,
                      verticalHitPadding: phone
                          ? const EdgeInsets.only(top: 6, bottom: 2)
                          : const EdgeInsets.only(top: 8, bottom: 4),
                    ),
                  ),
                ),
                Padding(
                  padding: phone
                      ? const EdgeInsets.fromLTRB(12, 0, 12, 8)
                      : const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : t.motionMedium,
                    child: recording
                        ? DockRecordingControls(
                            key: const ValueKey<_DockVariant>(
                              _DockVariant.recording,
                            ),
                            mediaId: chrome.mediaId,
                            phone: phone,
                            showLineMeta: showLineMeta,
                            playbackRate: playbackRate,
                            onSpeed: _openPlaybackRateSheet,
                            onCancel: () => unawaited(
                              ref
                                  .read(echoPracticeSessionProvider.notifier)
                                  .cancelRecording(),
                            ),
                            onStop: () => unawaited(
                              ref
                                  .read(echoPracticeSessionProvider.notifier)
                                  .toggleRecording(),
                            ),
                          )
                        : echoActive
                        ? DockEchoControls(
                            key: const ValueKey<_DockVariant>(
                              _DockVariant.echo,
                            ),
                            mediaId: chrome.mediaId,
                            phone: phone,
                            recording: recording,
                            showLineMeta: showLineMeta,
                            playbackRate: playbackRate,
                            playing: playing,
                            prevEnabled: prevEnabled,
                            nextEnabled: nextEnabled,
                            onPrev: interactions.prevLine,
                            onNext: interactions.nextLine,
                            onReplay: interactions.replayLine,
                            onTogglePlay: () => ref
                                .read(playerControllerProvider.notifier)
                                .togglePlay(),
                            onRecord: () => unawaited(
                              ref
                                  .read(echoPracticeSessionProvider.notifier)
                                  .toggleRecording(),
                            ),
                            onSpeed: _openPlaybackRateSheet,
                          )
                        : DockListenControls(
                            key: const ValueKey<_DockVariant>(
                              _DockVariant.listen,
                            ),
                            mediaId: chrome.mediaId,
                            phone: phone,
                            recording: recording,
                            showLineMeta: showLineMeta,
                            echoAvailable: hasLines || echoActive,
                            playing: playing,
                            buffering: buffering,
                            playbackRate: playbackRate,
                            showFullscreen: showFullscreen,
                            prevEnabled: prevEnabled,
                            nextEnabled: nextEnabled,
                            onPrev: interactions.prevLine,
                            onNext: interactions.nextLine,
                            onReplay: interactions.replayLine,
                            onTogglePlay: () => ref
                                .read(playerControllerProvider.notifier)
                                .togglePlay(),
                            onSpeed: _openPlaybackRateSheet,
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
