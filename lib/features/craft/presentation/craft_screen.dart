/// Craft 2.0 screen: single-screen Duet workbench with streaming cards and voice dock.
library;

import 'dart:async';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/domain/craft_route.dart';
import 'package:enjoy_player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_arbiter.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/craft_mini_echo_assessment.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen_day_header.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen_slots.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen_voice_sheet.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_draft_review_dialog.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_player_return_banner.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class CraftScreen extends ConsumerStatefulWidget {
  const CraftScreen({this.returnContext, super.key});

  final CraftReturnContext? returnContext;

  @override
  ConsumerState<CraftScreen> createState() => _CraftScreenState();
}

class _CraftScreenState extends ConsumerState<CraftScreen> {
  final TextEditingController _inputController = TextEditingController();
  CraftEntriesController? _craftEntries;
  bool _draftModalOpen = false;
  List<CraftEntryModel>? _lastTodayPersisted;
  int? _lastTodayKey;
  int _cachedTodayCount = 0;
  List<CraftEntryModel>? _lastFeedPersisted;
  CraftEntryModel? _lastStreamingEntry;
  List<CraftEntryModel> _cachedFeed = const [];

  int _resolveTodayCount(List<CraftEntryModel> persisted) {
    final todayKey = craftLocalDayKey(DateTime.now());
    if (identical(_lastTodayPersisted, persisted) &&
        _lastTodayKey == todayKey) {
      return _cachedTodayCount;
    }
    _lastTodayPersisted = persisted;
    _lastTodayKey = todayKey;
    _cachedTodayCount = countCraftEntriesOnLocalDay(persisted);
    return _cachedTodayCount;
  }

  List<CraftEntryModel> _resolveFeed(
    List<CraftEntryModel> persisted,
    CraftEntryModel? streamingEntry,
  ) {
    if (identical(_lastFeedPersisted, persisted) &&
        identical(_lastStreamingEntry, streamingEntry)) {
      return _cachedFeed;
    }
    _lastFeedPersisted = persisted;
    _lastStreamingEntry = streamingEntry;
    if (streamingEntry == null) {
      _cachedFeed = persisted;
    } else {
      _cachedFeed = <CraftEntryModel>[
        streamingEntry,
        for (final e in persisted)
          if (e.id != streamingEntry.id) e,
      ];
    }
    return _cachedFeed;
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
    if (craft != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(craft.stopAllPlayback());
        unawaited(craft.cancelActiveCapture());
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
    if (mediaId != null && widget.returnContext == null) {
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

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    final returnContext = widget.returnContext;
    if (returnContext != null) {
      openPlayerLaunch(
        context,
        PlayerLaunchRequest(
          mediaId: returnContext.mediaId,
          startSec: returnContext.positionSec,
          endSec: returnContext.endSec,
          restoreSession: false,
        ),
      );
      return;
    }
    router?.go('/');
  }

  void _prefillQuote(String quote) {
    _inputController.value = TextEditingValue(
      text: quote,
      selection: TextSelection.collapsed(offset: quote.length),
    );
  }

  Future<void> _openFocusedAssessment() async {
    final controller = ref.read(craftEntriesControllerProvider.notifier);
    final entryId = ref
        .read(craftEntriesControllerProvider)
        .effectiveFocusedEntryId;
    if (entryId == null) return;
    final entry = await controller.resolveEntry(entryId);
    if (entry == null || !mounted) return;
    await showCraftMiniEchoAssessmentFromWidgetRef(
      context: context,
      ref: ref,
      entry: entry,
    );
  }

  Future<void> _openDraftReviewModal() async {
    if (_draftModalOpen || !mounted) return;
    _draftModalOpen = true;
    final t = EnjoyThemeTokens.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= t.breakpointRail;
    final l10n = AppLocalizations.of(context)!;
    CraftDraftModalOutcome? outcome;
    try {
      outcome = await showCraftDraftReviewModal(
        context: context,
        isWide: isWide,
      );
    } finally {
      _draftModalOpen = false;
    }
    if (!mounted) return;
    final current = ref.read(craftEntriesControllerProvider);
    if (outcome == null &&
        current.draftReview != null &&
        current.longPassageAction == null) {
      ref.read(craftEntriesControllerProvider.notifier).dismissDraftReview();
      return;
    }
    switch (outcome) {
      case CraftDraftLibraryCreated(:final mediaId):
        if (widget.returnContext == null) {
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
          AppNotice.success(context, l10n.craftSaveToLibrarySuccess);
        }
      case CraftDraftCardsExtracted(:final count):
        AppNotice.success(context, l10n.craftExtractedCardsSuccess(count));
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    ref.listen<int>(
      craftEntriesControllerProvider.select((s) => s.assessmentRequestTick),
      (prev, next) {
        if (prev == next) return;
        unawaited(_openFocusedAssessment());
      },
    );
    ref.listen<bool>(
      craftEntriesControllerProvider.select((s) => s.draftReview != null),
      (prev, next) {
        if (prev != true && next && !_draftModalOpen) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                ref.read(craftEntriesControllerProvider).draftReview != null) {
              unawaited(_openDraftReviewModal());
            }
          });
        }
      },
    );
    final captureBusy = ref.watch(
      craftEntriesControllerProvider.select((s) => s.captureBusy),
    );

    final prompts = [
      l10n.craftEmptyChip1,
      l10n.craftEmptyChip2,
      l10n.craftEmptyChip3,
    ];

    return PopScope(
      canPop: !captureBusy,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(
          ref
              .read(craftEntriesControllerProvider.notifier)
              .cancelActiveCapture(),
        );
      },
      child: EnjoyPage(
        kind: EnjoyPageKind.hub,
        body: (context, metrics) {
          final isWide = metrics.paneWidth >= t.breakpointRail;
          final router = GoRouter.maybeOf(context);
          final canPopRoute =
              (router?.canPop() ?? true) || Navigator.of(context).canPop();
          final showBackButton =
              !isWide && (widget.returnContext != null || canPopRoute);

          final dock = CraftInputDockSlot(
            controller: _inputController,
            isWide: isWide,
            prompts: prompts,
            onSubmittedText: () => unawaited(_submitText()),
            onSubmittedPromptText: (text) => unawaited(_submitText(text)),
            onUpgradeVoiceLimit: router == null
                ? null
                : () => unawaited(router.push(kSubscriptionRoutePath)),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CraftTopBarSlot(
                isWide: isWide,
                showBackButton: showBackButton,
                resolveTodayCount: _resolveTodayCount,
                onBack: () => _navigateBack(context),
                onPickLanguageVoice: () => unawaited(
                  _showLanguageVoiceSheet(
                    context,
                    ref.read(craftEntriesControllerProvider),
                  ),
                ),
              ),
              if (widget.returnContext case final returnContext?)
                Padding(
                  padding: metrics.padding(top: t.space12, bottom: 0),
                  child: CraftPlayerReturnBanner(
                    returnContext: returnContext,
                    onReturnToPlayer: () => _navigateBack(context),
                    onUseQuote: _prefillQuote,
                  ),
                ),
              CraftBannersSlot(
                metrics: metrics,
                l10n: l10n,
                resolveFeed: _resolveFeed,
              ),
              Expanded(
                child: CraftFeedSlot(
                  metrics: metrics,
                  isWide: isWide,
                  prompts: prompts,
                  allowOpenPlayer: widget.returnContext == null,
                  resolveTodayCount: _resolveTodayCount,
                  resolveFeed: _resolveFeed,
                  onSubmitPrompt: (prompt) => unawaited(_submitText(prompt)),
                ),
              ),
              if (isWide)
                Padding(
                  padding: metrics.padding(top: t.space8, bottom: t.space16),
                  child: dock,
                )
              else
                dock,
            ],
          );
        },
      ),
    );
  }

  Future<void> _showLanguageVoiceSheet(
    BuildContext context,
    CraftEntriesState state,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final router = GoRouter.maybeOf(context);
    final picked = await showCraftLanguageVoiceSheet(
      context: context,
      targetLanguage: state.targetLanguage,
      voices: state.voices,
      activeVoice: state.activeVoice,
    );
    if (picked == null || !mounted) return;
    final lang = picked.language;
    if (lang != null) {
      ref.read(craftEntriesControllerProvider.notifier).setTargetLanguage(lang);
      return;
    }
    final voice = picked.voice;
    if (voice == null) return;
    if (voice.isPro && !state.proUnlocked) {
      AppNotice.info(
        this.context,
        l10n.craftVoiceProLocked,
        action: router == null
            ? null
            : (
                label: l10n.subscriptionUpgradeShort,
                onPressed: () => unawaited(router.push(kSubscriptionRoutePath)),
              ),
      );
      return;
    }
    ref
        .read(craftEntriesControllerProvider.notifier)
        .setSelectedVoice(voice.id);
  }
}
