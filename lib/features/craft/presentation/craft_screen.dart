/// Craft 2.0 screen: single-screen Duet workbench with streaming cards and voice dock.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen_day_header.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen_language_sheet.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen_voice_sheet.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_daily_echo_banner.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_day_grouped_feed.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_empty_feed.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_banner.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_input_dock.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_top_controls.dart';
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
        .where((e) => craftIsSameLocalDay(e.createdAt, now))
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
          final headerControls = CraftTopControls(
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
                  child: CraftDailyEchoBanner(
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
                  child: CraftFailureBanner(
                    failure: state.failure!,
                    l10n: l10n,
                    onDismiss: () => ref
                        .read(craftEntriesControllerProvider.notifier)
                        .clearFailure(),
                  ),
                ),
              Expanded(
                child: feed.isEmpty
                    ? CraftEmptyFeed(
                        prompts: [
                          l10n.craftEmptyChip1,
                          l10n.craftEmptyChip2,
                          l10n.craftEmptyChip3,
                        ],
                        onSubmitPrompt: (prompt) =>
                            unawaited(_submitText(prompt)),
                        padding: metrics.padding(
                          top: t.space12,
                          bottom: t.space12,
                        ),
                      )
                    : ListView(
                        padding: metrics.padding(
                          top: t.space4,
                          bottom: t.space16,
                        ),
                        children: [
                          CraftDayGroupedFeed(feed: feed, state: state),
                        ],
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

  Future<void> _showLanguageSheet(
    BuildContext context,
    CraftEntriesState state,
  ) async {
    final selected = await showCraftLanguageSheet(
      context: context,
      targetLanguage: state.targetLanguage,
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
    final picked = await showCraftVoiceSheet(
      context: context,
      voices: state.voices,
      activeVoice: state.activeVoice,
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
}
