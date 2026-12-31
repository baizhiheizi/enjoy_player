part of 'vocabulary_word_list.dart';

/// Search field and the Status / Language filter buttons.
class VocabularyWordToolbar extends ConsumerStatefulWidget {
  const VocabularyWordToolbar({super.key, this.compact = false});

  final bool compact;

  @override
  ConsumerState<VocabularyWordToolbar> createState() =>
      _VocabularyWordToolbarState();
}

class _VocabularyWordToolbarState extends ConsumerState<VocabularyWordToolbar> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(vocabularyListFiltersProvider).query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final filters = ref.watch(vocabularyListFiltersProvider);
    final languages = ref.watch(vocabularyListLanguagesProvider);
    final ctrl = ref.read(vocabularyListFiltersProvider.notifier);

    ref.listen<String>(vocabularyListFiltersProvider.select((f) => f.query), (
      prev,
      next,
    ) {
      if (next.isEmpty && _searchController.text.isNotEmpty) {
        _searchController.clear();
        setState(() {});
      }
    });

    final isCompact = widget.compact;
    final fieldHeight = isCompact
        ? _kToolbarHeightPhone
        : _kToolbarHeightDesktop;
    final pillHeight = isCompact ? 40.0 : _kToolbarHeightDesktop;
    final hasText = _searchController.text.isNotEmpty;

    final searchField = SizedBox(
      width: isCompact ? double.infinity : _kSearchWidthDesktop,
      height: fieldHeight,
      child: TextField(
        controller: _searchController,
        maxLines: 1,
        style: tt.bodyMedium?.copyWith(fontSize: 14, color: t.ink),
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(
          hintText: l10n.vocabularySearchPlaceholder,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: isCompact ? 11 : 8,
          ),
          prefixIcon: Icon(EnjoyIcons.search, size: 16, color: t.ink3),
          prefixIconConstraints: const BoxConstraints(minWidth: 36),
          suffixIcon: hasText
              ? EnjoyIconButton(
                  icon: EnjoyIcons.close,
                  variant: EnjoyButtonVariant.ghost,
                  size: fieldHeight,
                  tooltip: l10n.librarySearchClear,
                  onPressed: () {
                    _searchController.clear();
                    ctrl.clearQuery();
                    setState(() {});
                  },
                )
              : null,
          suffixIconConstraints: BoxConstraints.tightFor(
            width: fieldHeight,
            height: fieldHeight,
          ),
        ),
        onChanged: (value) {
          ctrl.setQuery(value);
          setState(() {});
        },
      ),
    );

    final statusMenu = EnjoyFilterMenu<VocabularyStatus?>(
      label: l10n.vocabularyFilterStatus,
      value: filters.status,
      active: filters.status != null,
      entries: [
        (null, l10n.vocabularyFilterAll),
        for (final s in VocabularyStatus.values)
          (s, vocabularyStatusLabel(l10n, s)),
      ],
      formatLabel: l10n.vocabularyFilterValue,
      height: pillHeight,
      onChanged: ctrl.setStatus,
    );

    final languageMenu = EnjoyFilterMenu<String?>(
      label: l10n.vocabularyFilterLanguage,
      value: filters.language,
      active: filters.language != null,
      entries: [
        (null, l10n.vocabularyFilterAll),
        for (final lang in languages) (lang, focusLanguageLabel(l10n, lang)),
      ],
      formatLabel: l10n.vocabularyFilterValue,
      height: pillHeight,
      onChanged: ctrl.setLanguage,
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          searchField,
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [statusMenu, languageMenu]),
        ],
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [searchField, statusMenu, languageMenu],
    );
  }
}

/// Subtle column header row for the desktop word table.
class VocabularyWordTableHeader extends StatelessWidget {
  const VocabularyWordTableHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: enjoyLetterSpacing(context, 0.4),
      color: t.ink3,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.line)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(22, 10, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.vocabularyWordColumn.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 120,
              child: Text(
                l10n.vocabularyFilterStatus.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 110,
              child: Text(
                l10n.vocabularyNextReviewColumn.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: _kLanguageColumnWidth,
              child: Text(
                l10n.vocabularyFilterLanguage.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
            const SizedBox(width: 36),
          ],
        ),
      ),
    );
  }
}
