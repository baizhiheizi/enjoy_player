/// Craft 2.0 screen: single-screen Duet workbench with streaming cards and voice dock.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/craft/presentation/craft_mini_echo_assessment.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_card.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_tooltip_label.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_card.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_input_dock.dart';
import 'package:enjoy_player/features/player/domain/player_launch_request.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftScreen extends ConsumerStatefulWidget {
  const CraftScreen({super.key});

  @override
  ConsumerState<CraftScreen> createState() => _CraftScreenState();
}

class _CraftScreenState extends ConsumerState<CraftScreen> {
  final TextEditingController _inputController = TextEditingController();
  String _textValue = '';
  CraftEntriesController? _craftEntries;
  bool _isCapturing = false;
  String? _recordingEchoEntryId;
  String? _startingEchoEntryId;

  @override
  void initState() {
    super.initState();
    _inputController.addListener(() {
      if (_textValue != _inputController.text) {
        setState(() => _textValue = _inputController.text);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _craftEntries ??= ref.read(craftEntriesControllerProvider.notifier);
  }

  @override
  void dispose() {
    _inputController.dispose();
    final craft = _craftEntries;
    if (craft != null &&
        (_isCapturing ||
            _recordingEchoEntryId != null ||
            _startingEchoEntryId != null)) {
      final recordingEchoId = _recordingEchoEntryId;
      final startingEchoId = _startingEchoEntryId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(craft.cancelCapture());
        if (recordingEchoId != null) {
          unawaited(craft.cancelMiniEcho(recordingEchoId));
        }
        if (startingEchoId != null) {
          unawaited(craft.cancelMiniEcho(startingEchoId));
        }
      });
    }
    super.dispose();
  }

  Future<void> _submitText([String? overrideText]) async {
    final text = overrideText ?? _inputController.text;
    if (overrideText == null) {
      _inputController.clear();
    }
    final mediaId = await ref
        .read(craftEntriesControllerProvider.notifier)
        .submitText(text);
    if (!mounted) return;
    if (mediaId != null) {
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final state = ref.watch(craftEntriesControllerProvider);
    _isCapturing = state.isCapturing;
    _recordingEchoEntryId = state.recordingEchoEntryId;
    _startingEchoEntryId = state.startingEchoEntryId;
    final entriesAsync = ref.watch(craftEntriesStreamProvider);
    final persisted = entriesAsync.valueOrNull ?? const <CraftEntryModel>[];
    final now = DateTime.now();
    final todayCount = persisted
        .where((e) => _isSameLocalDay(e.createdAt, now))
        .length;

    final feed = <CraftEntryModel>[
      if (state.streamingEntry != null) state.streamingEntry!,
      ...persisted.where((e) => e.id != state.streamingEntry?.id),
    ];

    return PopScope(
      canPop:
          !state.isCapturing &&
          state.recordingEchoEntryId == null &&
          state.startingEchoEntryId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final ctrl = ref.read(craftEntriesControllerProvider.notifier);
        if (state.isCapturing) {
          unawaited(ctrl.cancelCapture());
        }
        final recordingId = state.recordingEchoEntryId;
        if (recordingId != null) {
          unawaited(ctrl.cancelMiniEcho(recordingId));
        }
        final startingId = state.startingEchoEntryId;
        if (startingId != null) {
          unawaited(ctrl.cancelMiniEcho(startingId));
        }
      },
      child: EnjoyPage(
        kind: EnjoyPageKind.hub,
        body: (context, metrics) {
          final headerControls = _CraftTopControls(
            targetLanguage: state.targetLanguage,
            activeVoice: state.activeVoice,
            todayCount: todayCount,
            onPickLanguage: () => unawaited(_showLanguageSheet(context, state)),
            onPickVoice: () => unawaited(_showVoiceSheet(context, state)),
            onEchoToday: todayCount > 0
                ? () => unawaited(
                    ref
                        .read(craftEntriesControllerProvider.notifier)
                        .startDailyEcho(),
                  )
                : null,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EditorialHeader(
                widthMode: EditorialHeaderWidthMode.column,
                columnMaxWidth: t.hubMaxWidth,
                overline: l10n.craftOverline,
                title: l10n.craftScreenTitle,
                subtitle: l10n.craftV2Subtitle,
              ),
              Padding(
                padding: metrics.padding(top: 0, bottom: t.space12),
                child: headerControls,
              ),
              if (state.isDailyEchoActive)
                Padding(
                  padding: metrics.padding(top: 0, bottom: t.space12),
                  child: _DailyEchoBanner(
                    current: state.dailyEchoIndex + 1,
                    total: state.dailyEchoIds.length,
                    onNext: () => unawaited(
                      ref
                          .read(craftEntriesControllerProvider.notifier)
                          .nextDailyEcho(feed),
                    ),
                    onStop: () => ref
                        .read(craftEntriesControllerProvider.notifier)
                        .stopDailyEcho(),
                  ),
                ),
              if (state.failure != null)
                Padding(
                  padding: metrics.padding(top: 0, bottom: t.space12),
                  child: _FailureBanner(
                    failure: state.failure!,
                    l10n: l10n,
                    onDismiss: () => ref
                        .read(craftEntriesControllerProvider.notifier)
                        .clearFailure(),
                  ),
                ),
              Expanded(
                child: feed.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: metrics.padding(
                            top: t.space12,
                            bottom: t.space12,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 540),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const EnjoyLogoMark(size: 48, opacity: 0.45),
                                SizedBox(height: t.space12),
                                Text(
                                  l10n.craftEmptyTitle,
                                  textAlign: TextAlign.center,
                                  style: enjoyDisplayStyle(
                                    context,
                                    size: 22,
                                    color: t.ink,
                                  ),
                                ),
                                SizedBox(height: t.space16),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: t.space8,
                                  runSpacing: t.space8,
                                  children: [
                                    for (final prompt in [
                                      l10n.craftEmptyChip1,
                                      l10n.craftEmptyChip2,
                                      l10n.craftEmptyChip3,
                                    ])
                                      _InspirationChip(
                                        label: prompt,
                                        onTap: () =>
                                            unawaited(_submitText(prompt)),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView(
                        padding: metrics.padding(
                          top: t.space4,
                          bottom: t.space16,
                        ),
                        children: _buildDayGroupedFeed(
                          context,
                          feed,
                          state,
                          t,
                          l10n,
                        ),
                      ),
              ),
              Padding(
                padding: metrics.padding(top: t.space8, bottom: t.space16),
                child: CraftInputDock(
                  controller: _inputController,
                  textValue: _textValue,
                  isCapturing: state.isCapturing,
                  isBusy:
                      state.streamingEntry != null || state.isRoutingLongText,
                  amplitudeDb: state.captureAmplitudeDb,
                  onSubmittedText: () => unawaited(_submitText()),
                  onStartCapture: () => unawaited(
                    ref
                        .read(craftEntriesControllerProvider.notifier)
                        .startVoiceCapture(),
                  ),
                  onStopCapture: () => unawaited(
                    ref
                        .read(craftEntriesControllerProvider.notifier)
                        .stopAndSubmitVoice(),
                  ),
                  onCancelCapture: () => unawaited(
                    ref
                        .read(craftEntriesControllerProvider.notifier)
                        .cancelCapture(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildDayGroupedFeed(
    BuildContext context,
    List<CraftEntryModel> feed,
    CraftEntriesState state,
    EnjoyThemeTokens t,
    AppLocalizations l10n,
  ) {
    final widgets = <Widget>[];
    String? lastDayHeader;
    final ctrl = ref.read(craftEntriesControllerProvider.notifier);

    for (final entry in feed) {
      final header = _dayHeaderFor(context, entry.createdAt, l10n);
      if (header != lastDayHeader) {
        lastDayHeader = header;
        widgets.add(
          Padding(
            padding: EdgeInsets.only(
              top: widgets.isEmpty ? 0 : t.space16,
              bottom: t.space8,
            ),
            child: Text(
              header,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: t.ink3,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }

      widgets.add(
        Padding(
          padding: EdgeInsets.only(bottom: t.space12),
          child: CraftEntryCard(
            key: ValueKey('craft-entry-${entry.id}'),
            entry: entry,
            isPlaying: state.playingEntryId == entry.id,
            playingSpeed: state.playingSpeed,
            isLoadingAudio: state.loadingAudioEntryId == entry.id,
            isRecordingEcho: state.recordingEchoEntryId == entry.id,
            isAssessingEcho:
                state.assessingEchoEntryId == entry.id ||
                state.startingEchoEntryId == entry.id,
            isDailyEchoFocused: state.currentDailyEchoId == entry.id,
            isFocused: state.effectiveFocusedEntryId == entry.id,
            isPlayingTake: state.playingTakeEntryId == entry.id,
            streamingStatus: entry.isStreaming ? state.streamingStatus : null,
            miniEchoFeedback: miniEchoFeedbackFor(state, entry),
            playTooltip: hotkeyTooltipLabel(
              ref,
              'craft.togglePlay',
              l10n.hotkeysDescTogglePlay,
            ),
            recordTooltip: hotkeyTooltipLabel(
              ref,
              'craft.toggleRecording',
              l10n.craftMiniEchoTooltip,
            ),
            replayTooltip: hotkeyTooltipLabel(
              ref,
              'craft.playRecording',
              l10n.assessmentPlayMyRecording,
            ),
            assessmentTooltip: hotkeyTooltipLabel(
              ref,
              'craft.toggleAssessment',
              l10n.assessmentView,
            ),
            onFocus: () => ctrl.focusEntry(entry.id),
            onPlay: () => unawaited(ctrl.togglePlay(entry, speed: 1.0)),
            onPlaySlow: () => unawaited(ctrl.togglePlay(entry, speed: 0.85)),
            onSelectVariant: (v) => unawaited(ctrl.switchVariant(entry, v)),
            onToggleMiniEcho: () {
              if (state.recordingEchoEntryId == entry.id) {
                unawaited(ctrl.stopMiniEchoAndAssess(entry));
              } else {
                unawaited(ctrl.startMiniEcho(entry));
              }
            },
            onToggleTakePlayback: () =>
                unawaited(ctrl.toggleTakePlayback(entry)),
            onViewAssessment: () => unawaited(
              showCraftMiniEchoAssessmentFromWidgetRef(
                context: context,
                ref: ref,
                entry: entry,
              ),
            ),
            onSaveChunk: (h) => ctrl.saveHighlightChunk(entry, h),
            onEditSource: (text) => ctrl.updateSourceAndReRewrite(entry, text),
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
    return widgets;
  }

  Future<void> _showLanguageSheet(
    BuildContext context,
    CraftEntriesState state,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final choices = focusLanguageChoices(l10n);
    final selected = await showEnjoySheet<String>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final choice in choices)
              ListTile(
                title: Text(choice.label),
                trailing: choice.value == state.targetLanguage
                    ? const Icon(EnjoyIcons.check)
                    : null,
                onTap: () => Navigator.of(sheetCtx).pop(choice.value),
              ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      ref
          .read(craftEntriesControllerProvider.notifier)
          .setTargetLanguage(selected);
    }
  }

  Future<void> _showVoiceSheet(
    BuildContext context,
    CraftEntriesState state,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final router = GoRouter.maybeOf(context);
    final picked = await showEnjoySheet<CraftVoiceSpec>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                l10n.craftVoicePickerTitle,
                style: Theme.of(sheetCtx).textTheme.titleMedium,
              ),
            ),
            for (final voice in state.voices)
              ListTile(
                title: Text(voice.label),
                subtitle: Text(
                  '${voice.provider.toUpperCase()} · ${voice.locale}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (voice.isPro)
                      Icon(
                        EnjoyIcons.crown,
                        size: 16,
                        color: EnjoyThemeTokens.of(sheetCtx).brandInk,
                      ),
                    if (voice.id == state.activeVoice?.id) ...[
                      const SizedBox(width: 8),
                      const Icon(EnjoyIcons.check),
                    ],
                  ],
                ),
                onTap: () => Navigator.of(sheetCtx).pop(voice),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    if (picked.isPro && !state.proUnlocked) {
      AppNotice.info(
        this.context,
        l10n.craftVoiceProLocked,
        action: router == null
            ? null
            : (
                label: l10n.subscriptionUpgradeShort,
                onPressed: () => unawaited(router.push('/subscription')),
              ),
      );
      return;
    }
    ref
        .read(craftEntriesControllerProvider.notifier)
        .setSelectedVoice(picked.id);
  }

  static bool _isSameLocalDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  static String _dayHeaderFor(
    BuildContext context,
    DateTime createdAt,
    AppLocalizations l10n,
  ) {
    final now = DateTime.now();
    if (_isSameLocalDay(createdAt, now)) return l10n.craftTodayLabel;
    final yesterday = now.subtract(const Duration(days: 1));
    if (_isSameLocalDay(createdAt, yesterday)) return l10n.craftYesterdayLabel;
    final fmt = cachedDateFormat(
      'yMMMd',
      Localizations.localeOf(context).toLanguageTag(),
    );
    return fmt.format(createdAt.toLocal());
  }
}

class _CraftTopControls extends StatelessWidget {
  const _CraftTopControls({
    required this.targetLanguage,
    required this.activeVoice,
    required this.todayCount,
    required this.onPickLanguage,
    required this.onPickVoice,
    required this.onEchoToday,
  });

  final String targetLanguage;
  final CraftVoiceSpec? activeVoice;
  final int todayCount;
  final VoidCallback onPickLanguage;
  final VoidCallback onPickVoice;
  final VoidCallback? onEchoToday;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    return Wrap(
      spacing: t.space8,
      runSpacing: t.space8,
      children: [
        EnjoyButton.secondary(
          size: EnjoyButtonSize.small,
          icon: EnjoyIcons.language,
          onPressed: onPickLanguage,
          child: Text(focusLanguageLabel(l10n, targetLanguage)),
        ),
        EnjoyButton.secondary(
          size: EnjoyButtonSize.small,
          icon: activeVoice?.isPro == true
              ? EnjoyIcons.crown
              : EnjoyIcons.speak,
          onPressed: onPickVoice,
          child: Text(activeVoice?.label ?? l10n.craftVoiceLabel),
        ),
        if (onEchoToday != null)
          EnjoyButton.tonal(
            size: EnjoyButtonSize.small,
            icon: EnjoyIcons.repeat,
            onPressed: onEchoToday,
            child: Text(l10n.craftEchoToday(todayCount)),
          ),
      ],
    );
  }
}

class _DailyEchoBanner extends StatelessWidget {
  const _DailyEchoBanner({
    required this.current,
    required this.total,
    required this.onNext,
    required this.onStop,
  });

  final int current;
  final int total;
  final VoidCallback onNext;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    return EnjoyCard(
      elevated: false,
      color: t.brandSoft,
      padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: t.space8),
      child: Row(
        children: [
          Icon(EnjoyIcons.repeat, size: 16, color: t.brandInk),
          SizedBox(width: t.space8),
          Expanded(
            child: Text(
              l10n.craftDailyEchoProgress(current, total),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: t.brandInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          EnjoyButton.secondary(
            size: EnjoyButtonSize.small,
            onPressed: onNext,
            child: Text(l10n.craftDailyEchoNext),
          ),
          const SizedBox(width: 6),
          EnjoyIconButton(
            icon: EnjoyIcons.close,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onStop,
          ),
        ],
      ),
    );
  }
}

class _FailureBanner extends StatelessWidget {
  const _FailureBanner({
    required this.failure,
    required this.l10n,
    required this.onDismiss,
  });

  final CraftFailure failure;
  final AppLocalizations l10n;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return EnjoyCard(
      elevated: false,
      color: Theme.of(context).colorScheme.errorContainer,
      padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: t.space8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: CraftInlineFailure(failure: failure, l10n: l10n),
          ),
          EnjoyIconButton(
            icon: EnjoyIcons.close,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}

class _InspirationChip extends StatelessWidget {
  const _InspirationChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusFull),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space8,
        ),
        decoration: BoxDecoration(
          color: t.raised,
          borderRadius: BorderRadius.circular(t.radiusFull),
          border: Border.all(color: t.line),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: t.ink),
        ),
      ),
    );
  }
}
