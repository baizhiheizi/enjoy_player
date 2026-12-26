/// Export to Anki dialog: filters, Pro gate, progress, save/share.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/file_share_export.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_filter_pill.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_anki_export.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_anki_export_filters.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_filters.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_l10n.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

final _log = logNamed('VocabularyAnkiExportDialog');

Future<void> showVocabularyAnkiExportDialog(BuildContext context) {
  return showEnjoyDialog<void>(
    context: context,
    builder: (ctx) => const VocabularyAnkiExportDialog(),
  );
}

class VocabularyAnkiExportDialog extends ConsumerStatefulWidget {
  const VocabularyAnkiExportDialog({super.key});

  @override
  ConsumerState<VocabularyAnkiExportDialog> createState() =>
      _VocabularyAnkiExportDialogState();
}

class _VocabularyAnkiExportDialogState
    extends ConsumerState<VocabularyAnkiExportDialog> {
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
    final status = ref.watch(subscriptionStatusProvider).valueOrNull;
    final isPaid = vocabularyAnkiExportAllowedFrom(
      tier: ref.watch(currentTierProvider),
      subscriptionIsPaid: status?.isPaidTier,
    );
    final itemsAsync = ref.watch(vocabularyItemsProvider);

    return AlertDialog(
      title: Text(l10n.vocabularyExportDialogTitle),
      content: SizedBox(
        width: 420,
        child: itemsAsync.when(
          loading: () => const SizedBox(
            height: 120,
            child: Center(child: LoadingIcon(size: 24)),
          ),
          error: (e, _) => Text(l10n.errorGenericLoadFailed),
          data: (items) {
            if (!isPaid) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.vocabularyProRequiredDescription),
                  SizedBox(height: t.space16),
                  EnjoyButton.brand(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await context.push(kSubscriptionRoutePath);
                    },
                    child: Text(l10n.vocabularyUpgradeToPro),
                  ),
                ],
              );
            }

            final languages = _languagesFor(items);
            final filtered = _filteredFor(items, _filters);

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.vocabularyExportSparseCacheHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                SizedBox(height: t.space12),
                TextField(
                  decoration: InputDecoration(
                    hintText: l10n.vocabularySearchPlaceholder,
                    isDense: true,
                  ),
                  onChanged: _onQueryChanged,
                ),
                SizedBox(height: t.space12),
                Wrap(
                  spacing: t.space8,
                  runSpacing: t.space8,
                  children: [
                    EnjoyFilterMenu<VocabularyStatus?>(
                      label: l10n.vocabularyFilterStatus,
                      height: 36,
                      value: _filters.status,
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
                      height: 36,
                      value: _filters.language,
                      entries: [
                        (null, l10n.vocabularyFilterAll),
                        for (final lang in languages) (lang, lang),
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
                SizedBox(height: t.space8),
                Text(
                  filtered.isEmpty
                      ? l10n.vocabularyNoItemsToExport
                      : '${filtered.length}',
                ),
                if (_exporting) ...[
                  SizedBox(height: t.space12),
                  LinearProgressIndicator(value: _progress.clamp(0.0, 1.0)),
                  SizedBox(height: t.space4),
                  Text(l10n.vocabularyExportProgress),
                ],
              ],
            );
          },
        ),
      ),
      actions: [
        EnjoyButton.secondary(
          onPressed: _exporting ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.vocabularyCancel),
        ),
        if (isPaid)
          EnjoyButton.brand(
            onPressed: _exporting ? null : () => _export(context, l10n),
            child: Text(l10n.vocabularyExport),
          ),
      ],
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
      final status = ref.read(subscriptionStatusProvider).valueOrNull;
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
