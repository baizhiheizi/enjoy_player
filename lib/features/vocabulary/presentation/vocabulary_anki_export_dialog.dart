/// Export to Anki adaptive sheet: filters, Pro gate, progress, save/share.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/file_share_export.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_filter_pill.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_anki_export.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_anki_export_filters.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_filters.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_l10n.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final _log = logNamed('VocabularyAnkiExportDialog');

const double _kExportDialogMaxWidth = 460;

/// Bottom sheet on phones, centered dialog on wide panes.
Future<void> showVocabularyAnkiExportDialog(BuildContext context) {
  final isSheet =
      MediaQuery.sizeOf(context).width <
      EnjoyThemeTokens.of(context).breakpointCompact;
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => VocabularyAnkiExportDialog(isSheet: isSheet),
  );
}

class VocabularyAnkiExportDialog extends ConsumerStatefulWidget {
  const VocabularyAnkiExportDialog({super.key, this.isSheet = false});

  final bool isSheet;

  @override
  ConsumerState<VocabularyAnkiExportDialog> createState() =>
      _VocabularyAnkiExportDialogState();
}

class _VocabularyAnkiExportDialogState
    extends ConsumerState<VocabularyAnkiExportDialog> {
  final _searchController = TextEditingController();
  VocabularyAnkiExportFilters _filters = const VocabularyAnkiExportFilters();
  var _exporting = false;
  double _progress = 0;
  Timer? _queryDebounce;
  String _pendingQuery = '';
  List<VocabularyItem>? _lastLanguagesItems;
  List<String> _cachedLanguages = const [];
  List<VocabularyItem>? _lastFilteredItems;
  VocabularyAnkiExportFilters? _lastFilteredSpec;
  List<VocabularyItem> _cachedFiltered = const [];

  @override
  void dispose() {
    _queryDebounce?.cancel();
    _queryDebounce = null;
    _searchController.dispose();
    super.dispose();
  }

  List<String> _languagesFor(List<VocabularyItem> items) {
    if (identical(_lastLanguagesItems, items)) {
      return _cachedLanguages;
    }
    _lastLanguagesItems = items;
    _cachedLanguages = items.map((i) => i.language).toSet().toList()..sort();
    return _cachedLanguages;
  }

  List<VocabularyItem> _filteredFor(
    List<VocabularyItem> items,
    VocabularyAnkiExportFilters filters,
  ) {
    if (identical(_lastFilteredItems, items) && _lastFilteredSpec == filters) {
      return _cachedFiltered;
    }
    _lastFilteredItems = items;
    _lastFilteredSpec = filters;
    _cachedFiltered = filterVocabularyItems(items, filters);
    return _cachedFiltered;
  }

  void _onQueryChanged(String value) {
    _pendingQuery = value;
    _queryDebounce?.cancel();
    _queryDebounce = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      setState(() => _filters = _filters.copyWith(query: _pendingQuery));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final theme = Theme.of(context);
    final tt = theme.textTheme;
    final status = ref.watch(subscriptionStatusViewProvider).value;
    final isPaid = vocabularyAnkiExportAllowedFrom(
      tier: ref.watch(currentTierProvider),
      subscriptionIsPaid: status?.isPaidTier,
    );
    final itemsAsync = ref.watch(vocabularyItemsProvider);
    final items = itemsAsync.value;
    final filtered = items == null ? null : _filteredFor(items, _filters);
    final canExport =
        isPaid && !_exporting && filtered != null && filtered.isNotEmpty;
    final keyboardInset = widget.isSheet
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    final header = widget.isSheet
        ? SheetHeader(title: l10n.vocabularyExportDialogTitle)
        : Padding(
            padding: EdgeInsets.fromLTRB(
              t.space20,
              t.space20,
              t.space12,
              t.space12,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          l10n.vocabularyExportDialogTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              theme.dialogTheme.titleTextStyle ?? tt.titleLarge,
                        ),
                      ),
                      const SizedBox(width: 8),
                      EnjoyTierBadge(
                        label: l10n.vocabularyProBadge,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                      ),
                    ],
                  ),
                ),
                EnjoyIconButton(
                  icon: EnjoyIcons.close,
                  variant: EnjoyButtonVariant.ghost,
                  size: 36,
                  tooltip: l10n.lookupClose,
                  onPressed: _exporting
                      ? null
                      : () => Navigator.of(context).pop(),
                ),
              ],
            ),
          );

    final body = itemsAsync.when(
      loading: () => SizedBox(
        height: 120,
        child: Center(child: LoadingIcon(size: 24, color: t.brandInk)),
      ),
      error: (e, _) => Text(
        l10n.errorGenericLoadFailed,
        style: tt.bodyMedium?.copyWith(color: t.danger),
      ),
      data: (list) {
        if (!isPaid) {
          return DecoratedBox(
            decoration: ShapeDecoration(
              color: t.sunk,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(t.radiusTile),
                side: BorderSide(color: t.line),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(t.space16),
              child: Text(
                l10n.vocabularyProRequiredDescription,
                style: tt.bodyMedium?.copyWith(color: t.ink2, height: 1.5),
              ),
            ),
          );
        }

        final languages = _languagesFor(list);
        final matched = filtered!;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.vocabularyExportSparseCacheHint,
              style: tt.bodySmall?.copyWith(color: t.ink2, height: 1.45),
            ),
            SizedBox(height: t.space12),
            TextField(
              controller: _searchController,
              enabled: !_exporting,
              maxLines: 1,
              decoration: InputDecoration(
                hintText: l10n.vocabularySearchPlaceholder,
                prefixIcon: Icon(EnjoyIcons.search, size: 16, color: t.ink3),
                prefixIconConstraints: const BoxConstraints(minWidth: 36),
                isDense: true,
              ),
              onChanged: _onQueryChanged,
            ),
            SizedBox(height: t.space12),
            IgnorePointer(
              ignoring: _exporting,
              child: AnimatedOpacity(
                duration: enjoyMotionDuration(context, t.motionFast),
                opacity: _exporting ? 0.5 : 1,
                child: Wrap(
                  spacing: t.space8,
                  runSpacing: t.space8,
                  children: [
                    EnjoyFilterMenu<VocabularyStatus?>(
                      label: l10n.vocabularyFilterStatus,
                      height: widget.isSheet ? 40 : 36,
                      value: _filters.status,
                      active: _filters.status != null,
                      formatLabel: l10n.vocabularyFilterValue,
                      entries: [
                        (null, l10n.vocabularyFilterAll),
                        for (final s in VocabularyStatus.values)
                          (s, vocabularyStatusLabel(l10n, s)),
                      ],
                      onChanged: (v) {
                        if (_exporting) return;
                        setState(() {
                          _filters = v == null
                              ? _filters.copyWith(clearStatus: true)
                              : _filters.copyWith(status: v);
                        });
                      },
                    ),
                    EnjoyFilterMenu<String?>(
                      label: l10n.vocabularyFilterLanguage,
                      height: widget.isSheet ? 40 : 36,
                      value: _filters.language,
                      active: _filters.language != null,
                      formatLabel: l10n.vocabularyFilterValue,
                      entries: [
                        (null, l10n.vocabularyFilterAll),
                        for (final lang in languages)
                          (lang, focusLanguageLabel(l10n, lang)),
                      ],
                      onChanged: (v) {
                        if (_exporting) return;
                        setState(() {
                          _filters = v == null
                              ? _filters.copyWith(clearLanguage: true)
                              : _filters.copyWith(language: v);
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: t.space12),
            Text(
              matched.isEmpty
                  ? l10n.vocabularyNoItemsToExport
                  : l10n.vocabularyExportWordCount(matched.length),
              style: tt.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: matched.isEmpty ? t.ink3 : t.ink2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (_exporting) ...[
              SizedBox(height: t.space12),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Container(
                  height: 5,
                  width: double.infinity,
                  color: t.sunk,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: _progress.clamp(0.0, 1.0),
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(gradient: t.logo),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: t.space4 + 2),
              Text(
                l10n.vocabularyExportProgress,
                style: tt.labelSmall?.copyWith(color: t.ink3),
              ),
            ],
          ],
        );
      },
    );

    final footer = Padding(
      padding: EdgeInsets.fromLTRB(t.space20, t.space12, t.space20, t.space20),
      child: Row(
        mainAxisAlignment: widget.isSheet
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.end,
        children: [
          EnjoyButton.secondary(
            onPressed: _exporting ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.vocabularyCancel),
          ),
          if (!widget.isSheet) SizedBox(width: t.space8),
          if (isPaid)
            EnjoyButton.brand(
              onPressed: canExport
                  ? () => unawaited(_export(context, l10n))
                  : null,
              child: Text(l10n.vocabularyExport),
            )
          else
            EnjoyButton.brand(
              onPressed: () async {
                Navigator.of(context).pop();
                await context.push(kSubscriptionRoutePath);
              },
              child: Text(l10n.vocabularyUpgradeToPro),
            ),
        ],
      ),
    );

    return PopScope(
      canPop: !_exporting,
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboardInset),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: _kExportDialogMaxWidth,
              maxHeight: maxHeight,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: t.space20),
                    child: body,
                  ),
                ),
                footer,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _export(BuildContext context, AppLocalizations l10n) async {
    if (_queryDebounce?.isActive ?? false) {
      _queryDebounce?.cancel();
      _queryDebounce = null;
      _filters = _filters.copyWith(query: _pendingQuery);
    }
    setState(() {
      _exporting = true;
      _progress = 0;
    });
    try {
      final repo = ref.read(vocabularyRepositoryProvider);
      final status = ref.read(subscriptionStatusViewProvider).value;
      final isPaid = vocabularyAnkiExportAllowedFrom(
        tier: ref.read(currentTierProvider),
        subscriptionIsPaid: status?.isPaidTier,
      );
      final outcome = await runVocabularyAnkiExport(
        isPaid: isPaid,
        listAll: repo.listAll,
        getContextsForItems: repo.getContextsForItems,
        filters: _filters,
        dialogTitle: l10n.vocabularyExportDialogTitle,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!context.mounted) return;
      switch (outcome) {
        case FileShareOutcome.shared:
        case FileShareOutcome.saved:
          AppNotice.success(context, l10n.vocabularyExportSuccess);
          Navigator.of(context).pop();
        case FileShareOutcome.cancelled:
          AppNotice.info(context, l10n.vocabularyExportCancelled);
        case FileShareOutcome.failed:
          AppNotice.error(context, l10n.vocabularyExportError);
      }
    } on VocabularyAnkiExportPaidRequiredException {
      if (!context.mounted) return;
      AppNotice.error(context, l10n.vocabularyProRequired);
    } on StateError catch (e) {
      if (!context.mounted) return;
      if (e.message == 'no_items_to_export') {
        AppNotice.error(context, l10n.vocabularyNoItemsToExport);
      } else {
        AppNotice.error(context, l10n.vocabularyExportError);
      }
    } on Object catch (e, st) {
      _log.warning('Anki export failed: $e', e, st);
      if (!context.mounted) return;
      AppNotice.error(context, l10n.vocabularyExportError);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}
