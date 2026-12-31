/// Day-grouped Craft entry cards with localized day headers.
library;

import 'dart:async';

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/file_share_export.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/utils/sliver_key_index.dart';
import 'package:enjoy_player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_arbiter.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/craft_mini_echo_assessment.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen_day_header.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_card.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_top_controls.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_tooltip_label.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

sealed class _CraftFeedItem {
  const _CraftFeedItem();
}

final class _CraftDayHeaderItem extends _CraftFeedItem {
  const _CraftDayHeaderItem({
    required this.dayKey,
    required this.headerText,
    required this.isFirst,
    required this.showDailyEchoPill,
  });

  final String dayKey;
  final String headerText;
  final bool isFirst;
  final bool showDailyEchoPill;
}

final class _CraftEntryItem extends _CraftFeedItem {
  const _CraftEntryItem(this.entry);

  final CraftEntryModel entry;
}

class CraftDayGroupedFeed extends ConsumerStatefulWidget {
  const CraftDayGroupedFeed({
    required this.feed,
    required this.state,
    required this.isWide,
    this.todayCount = 0,
    this.allowOpenPlayer = true,
    this.onEchoToday,
    super.key,
  });

  final List<CraftEntryModel> feed;
  final CraftEntriesState state;
  final bool isWide;
  final int todayCount;
  final bool allowOpenPlayer;
  final VoidCallback? onEchoToday;

  @override
  ConsumerState<CraftDayGroupedFeed> createState() =>
      _CraftDayGroupedFeedState();
}

class _CraftDayGroupedFeedState extends ConsumerState<CraftDayGroupedFeed> {
  List<CraftEntryModel>? _lastFeed;
  int? _lastTodayCount;
  bool? _lastAllowDailyEchoPill;
  String? _lastLocaleTag;
  int? _lastTodayKey;
  List<_CraftFeedItem> _cachedItems = const [];

  List<_CraftFeedItem> _resolveItems(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final now = DateTime.now();
    final todayKey = craftLocalDayKey(now);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final allowDailyEchoPill =
        !widget.isWide &&
        widget.onEchoToday != null &&
        !widget.state.isDailyEchoActive;

    if (identical(_lastFeed, widget.feed) &&
        _lastTodayCount == widget.todayCount &&
        _lastAllowDailyEchoPill == allowDailyEchoPill &&
        _lastLocaleTag == localeTag &&
        _lastTodayKey == todayKey) {
      return _cachedItems;
    }

    final yesterdayKey = craftLocalDayKey(
      now.subtract(const Duration(days: 1)),
    );
    final items = <_CraftFeedItem>[];
    int? lastDayKey;
    String? lastDayHeader;
    final headerByDayKey = <int, String>{};

    for (final entry in widget.feed) {
      final local = entry.createdAt.toLocal();
      final dayKey = local.year * 10000 + local.month * 100 + local.day;
      if (dayKey != lastDayKey) {
        lastDayKey = dayKey;
        final header = headerByDayKey[dayKey] ??= craftDayHeaderForLocal(
          context,
          local,
          l10n,
          todayDayKey: todayKey,
          yesterdayDayKey: yesterdayKey,
          localeTag: localeTag,
        );
        if (header != lastDayHeader) {
          lastDayHeader = header;
          final isTodayHeader = dayKey == todayKey;
          final headerText = isTodayHeader && widget.todayCount > 0
              ? l10n.craftDayCountLabel(header, widget.todayCount)
              : header;
          items.add(
            _CraftDayHeaderItem(
              dayKey: header,
              headerText: headerText,
              isFirst: items.isEmpty,
              showDailyEchoPill: isTodayHeader && allowDailyEchoPill,
            ),
          );
        }
      }
      items.add(_CraftEntryItem(entry));
    }

    _lastFeed = widget.feed;
    _lastTodayCount = widget.todayCount;
    _lastAllowDailyEchoPill = allowDailyEchoPill;
    _lastLocaleTag = localeTag;
    _lastTodayKey = todayKey;
    _cachedItems = items;
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final ctrl = ref.read(craftEntriesControllerProvider.notifier);
    final state = widget.state;

    final playTooltip = hotkeyTooltipLabel(
      ref,
      'craft.togglePlay',
      l10n.hotkeysDescTogglePlay,
    );
    final recordTooltip = hotkeyTooltipLabel(
      ref,
      'craft.toggleRecording',
      l10n.craftMiniEchoTooltip,
    );
    final replayTooltip = hotkeyTooltipLabel(
      ref,
      'craft.playRecording',
      l10n.assessmentPlayMyRecording,
    );
    final assessmentTooltip = hotkeyTooltipLabel(
      ref,
      'craft.toggleAssessment',
      l10n.assessmentView,
    );

    final items = _resolveItems(context, l10n);

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final item = items[index];
          switch (item) {
            case _CraftDayHeaderItem():
              return Padding(
                key: ValueKey<String>('craft-day-${item.dayKey}'),
                padding: EdgeInsets.only(
                  top: item.isFirst ? 0 : t.space16,
                  bottom: t.space8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.headerText,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: t.ink3,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    if (item.showDailyEchoPill)
                      CraftDailyEchoPill(
                        label: l10n.craftEchoToday(widget.todayCount),
                        onTap: widget.onEchoToday!,
                      ),
                  ],
                ),
              );
            case _CraftEntryItem(:final entry):
              final isFocused = state.effectiveFocusedEntryId == entry.id;
              final isDailyFocused = state.currentDailyEchoId == entry.id;
              final dimmed =
                  state.isDailyEchoActive && !isFocused && !isDailyFocused;
              final isEchoBusy = !state.canToggleEcho(entry.id);
              return Padding(
                key: ValueKey<String>('craft-entry-${entry.id}'),
                padding: EdgeInsets.only(bottom: t.space12),
                child: AnimatedOpacity(
                  duration: enjoyMotionDuration(context, t.motionFast),
                  opacity: dimmed ? 0.45 : 1.0,
                  child: CraftEntryCard(
                    entry: entry,
                    isPlaying: state.playingEntryId == entry.id,
                    playingSpeed: state.playingSpeed,
                    isLoadingAudio: state.loadingAudioEntryId == entry.id,
                    isRecordingEcho: state.recordingEchoEntryId == entry.id,
                    isAssessingEcho:
                        state.assessingEchoEntryId == entry.id ||
                        state.startingEchoEntryId == entry.id,
                    isEchoBusy: isEchoBusy,
                    isDailyEchoFocused: isDailyFocused,
                    isFocused: isFocused,
                    isPlayingTake: state.playingTakeEntryId == entry.id,
                    isWide: widget.isWide,
                    showIpa: state.showIpa,
                    defaultNotesExpanded:
                        widget.isWide || widget.feed.length <= 1,
                    streamingStatus: entry.isStreaming
                        ? state.streamingStatus
                        : null,
                    miniEchoFeedback: miniEchoFeedbackFor(state, entry),
                    playTooltip: playTooltip,
                    recordTooltip: recordTooltip,
                    replayTooltip: replayTooltip,
                    assessmentTooltip: assessmentTooltip,
                    onFocus: () => ctrl.focusEntry(entry.id),
                    onPlay: () => unawaited(ctrl.togglePlay(entry, speed: 1.0)),
                    onPlaySlow: () =>
                        unawaited(ctrl.togglePlay(entry, speed: 0.85)),
                    onSelectVariant: (v) =>
                        unawaited(ctrl.switchVariant(entry, v)),
                    onSelectVariantWithSpeed: (v, speed) =>
                        unawaited(ctrl.switchVariant(entry, v, speed: speed)),
                    onToggleMiniEcho: () =>
                        unawaited(ctrl.toggleMiniEcho(entry)),
                    onCancelMiniEcho: () =>
                        unawaited(ctrl.cancelMiniEcho(entry.id)),
                    onToggleTakePlayback: () =>
                        unawaited(ctrl.toggleTakePlayback(entry)),
                    onViewAssessment: (initialWordIndex) => unawaited(
                      showCraftMiniEchoAssessmentFromWidgetRef(
                        context: context,
                        ref: ref,
                        entry: entry,
                        initialSelectedWordIndex: initialWordIndex,
                      ),
                    ),
                    onTapSentence: (offset) =>
                        unawaited(ctrl.playFromOffset(entry, offset)),
                    onTapSentenceSlow: (offset) => unawaited(
                      ctrl.playFromOffset(entry, offset, speed: 0.85),
                    ),
                    onTapSentenceWithSpeed: (offset, speed) => unawaited(
                      ctrl.playFromOffset(entry, offset, speed: speed),
                    ),
                    onSaveChunk: (h) => ctrl.saveHighlightChunk(entry, h),
                    onSaveToLibrary: () async {
                      final mediaId = await ctrl.saveEntryToLibrary(entry);
                      if (!context.mounted) return;
                      if (mediaId != null) {
                        if (widget.allowOpenPlayer) {
                          openPlayerLaunch(
                            context,
                            PlayerLaunchRequest(
                              mediaId: mediaId,
                              startSec: 0,
                              autoplay: true,
                              activateClipWindow: true,
                              restoreSession: false,
                            ),
                          );
                        } else {
                          AppNotice.success(
                            context,
                            l10n.craftSaveToLibrarySuccess,
                          );
                        }
                        return;
                      }
                      final failure = ref
                          .read(craftEntriesControllerProvider)
                          .failure;
                      if (failure is CraftSignInRequiredFailure) return;
                      AppNotice.error(context, l10n.craftSaveToLibraryFailed);
                    },
                    onDownloadAudio: () async {
                      final outcome = await ctrl.exportEntryAudio(entry);
                      if (!context.mounted) return;
                      switch (outcome) {
                        case FileShareOutcome.shared:
                        case FileShareOutcome.saved:
                          AppNotice.success(
                            context,
                            l10n.craftDownloadAudioSuccess,
                          );
                        case FileShareOutcome.cancelled:
                          break;
                        case FileShareOutcome.failed:
                          AppNotice.error(
                            context,
                            l10n.craftDownloadAudioFailed,
                          );
                      }
                    },
                    onEditSource:
                        (text, {contextNote, includeContextNote = false}) =>
                            ctrl.updateSourceAndReRewrite(
                              entry,
                              text,
                              contextNote: contextNote,
                              includeContextNote: includeContextNote,
                            ),
                    readEditFailure: () =>
                        ref.read(craftEntriesControllerProvider).failure,
                    onDelete: () {
                      unawaited(ctrl.softDeleteEntry(entry));
                      AppNotice.info(
                        context,
                        l10n.craftEntryDeletedUndo,
                        action: (
                          label: l10n.craftUndoAction,
                          onPressed: () => unawaited(ctrl.undoDelete(entry.id)),
                        ),
                      );
                    },
                  ),
                ),
              );
          }
        },
        childCount: items.length,
        findChildIndexCallback: sliverPrefixedIdLookup<_CraftFeedItem>(
          items: items,
          prefix: 'craft-',
          idOf: (item) => switch (item) {
            _CraftDayHeaderItem(:final dayKey) => 'day-$dayKey',
            _CraftEntryItem(:final entry) => 'entry-${entry.id}',
          },
        ),
      ),
    );
  }
}
