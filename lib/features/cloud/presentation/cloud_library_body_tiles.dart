part of 'cloud_library_body.dart';

String _coverSeed(RemoteLibraryItem item) {
  final m = item.md5?.trim();
  if (m != null && m.isNotEmpty) return m;
  return item.id;
}

String? _thumbUrl(RemoteLibraryItem item) {
  return remoteThumbnailForCard(
    item.thumbnailUrl,
    youtubeVideoId: item.provider == kProviderYoutube ? item.md5 : null,
    mediaUrl: item.mediaUrl,
  );
}

String? _cloudSubtitle(
  BuildContext context,
  AppLocalizations l10n,
  RemoteLibraryItem item,
) {
  final stamp = item.effectiveUpdatedAt ?? item.effectiveCreatedAt;
  if (stamp == null) return null;
  final locale = Localizations.localeOf(context).toLanguageTag();
  return l10n.libraryTileAdded(relativeDayLabel(l10n, locale, stamp));
}

String? _cloudLanguageCode(RemoteLibraryItem item) {
  if (item.language == kUnknownMediaLanguageTag) return null;
  return languageCodeLabel(item.language);
}

/// Shared "is in library / add to library" state for cloud list/grid tiles.
mixin _CloudItemMembershipMixin<W extends ConsumerStatefulWidget>
    on ConsumerState<W> {
  bool _busy = false;

  RemoteLibraryItem get cloudItem;

  bool? get inLibrary => ref.watch(
    cloudLocalMediaIdsProvider(cloudItem.isVideo)
        .select((asyncIds) => asyncIds.asData?.value.contains(cloudItem.id)),
  );

  String? get playingMediaId => ref.watch(activePlaybackMediaIdProvider);

  String? get heroArtworkMediaId {
    if (inLibrary != true) return null;
    return playingMediaId == cloudItem.id ? null : cloudItem.id;
  }

  Future<void> handleCardTap(BuildContext context) async {
    if (_busy) return;
    if (inLibrary == true) {
      openPlayerRoute(context, cloudItem.id);
      return;
    }
    final added = await addToLibrary(showSuccessNotice: false);
    if (added && context.mounted) {
      openPlayerRoute(context, cloudItem.id);
    }
  }

  Future<bool> addToLibrary({bool showSuccessNotice = true}) async {
    if (_busy) return false;
    final l10n = AppLocalizations.of(context)!;
    final add = ref.read(cloudAddToLibraryProvider);
    setState(() => _busy = true);
    try {
      await add.add(cloudItem);
      if (!mounted) return false;
      setState(() => _busy = false);
      if (showSuccessNotice) {
        AppNotice.success(context, l10n.cloudAddedToLibrary);
      }
      return true;
    } on Object catch (e, st) {
      _log.warning(
        'Failed to add cloud item ${cloudItem.id} to library',
        e,
        st,
      );
      if (mounted) {
        setState(() => _busy = false);
        AppNotice.error(context, l10n.errorGenericLoadFailed);
      }
      return false;
    }
  }
}

class _CloudAudioRow extends ConsumerStatefulWidget {
  const _CloudAudioRow({required this.item, super.key});

  final RemoteLibraryItem item;

  @override
  ConsumerState<_CloudAudioRow> createState() => _CloudAudioRowState();
}

class _CloudAudioRowState extends ConsumerState<_CloudAudioRow>
    with _CloudItemMembershipMixin {
  @override
  RemoteLibraryItem get cloudItem => widget.item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final item = widget.item;
    final dur = formatDurationHmsSeconds(item.durationSeconds);
    final seed = _coverSeed(item);
    final accent = generativeAccentForSeed(seed);

    final phone = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final trailingSize = phone ? t.iconButtonSizePhone : 36.0;

    Widget trailing;
    if (_busy) {
      trailing = SizedBox(
        width: trailingSize,
        height: trailingSize,
        child: Center(child: LoadingIcon(size: 18, color: t.ink2)),
      );
    } else if (inLibrary == true) {
      trailing = SizedBox(
        width: trailingSize,
        height: trailingSize,
        child: Center(
          child: Icon(EnjoyIcons.checkCircleFill, color: t.brandInk, size: 20),
        ),
      );
    } else {
      trailing = EnjoyIconButton(
        icon: EnjoyIcons.libraryAdd,
        tooltip: l10n.cloudAddToLibraryTooltip,
        variant: EnjoyButtonVariant.ghost,
        size: trailingSize,
        onPressed: () => unawaited(addToLibrary()),
      );
    }

    return MediaCardRow(
      title: item.title,
      subtitle: _cloudSubtitle(context, l10n, item),
      maxTitleLines: 1,
      language: _cloudLanguageCode(item),
      durationLabel: item.durationSeconds > 0 ? dur : null,
      thumbnailFile: null,
      thumbnailNetworkUrl: _thumbUrl(item),
      coverSeed: seed,
      isVideo: false,
      accentColor: accent,
      heroArtworkMediaId: heroArtworkMediaId,
      trailing: trailing,
      providerBadge: item.provider == kProviderYoutube
          ? l10n.youtubeBadge
          : null,
      onTap: () => unawaited(handleCardTap(context)),
    );
  }
}

class _CloudVideoTile extends ConsumerStatefulWidget {
  const _CloudVideoTile({required this.item});

  final RemoteLibraryItem item;

  @override
  ConsumerState<_CloudVideoTile> createState() => _CloudVideoTileState();
}

class _CloudVideoTileState extends ConsumerState<_CloudVideoTile>
    with _CloudItemMembershipMixin {
  @override
  RemoteLibraryItem get cloudItem => widget.item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final item = widget.item;
    final dur = formatDurationHmsSeconds(item.durationSeconds);
    final seed = _coverSeed(item);
    final accent = generativeAccentForSeed(seed);
    final isInLibrary = inLibrary == true;

    return MediaCardTile(
      title: item.title,
      subtitle: _cloudSubtitle(context, l10n, item),
      language: _cloudLanguageCode(item),
      languagePlacement: MediaCardLanguagePlacement.title,
      durationLabel: item.durationSeconds > 0 ? dur : null,
      thumbnailFile: null,
      thumbnailNetworkUrl: _thumbUrl(item),
      coverSeed: seed,
      isVideo: true,
      accentColor: accent,
      heroArtworkMediaId: heroArtworkMediaId,
      adding: _busy,
      inLibrary: isInLibrary,
      topEndOverlay: (!_busy && !isInLibrary)
          ? MediaCardGlassIconButton(
              icon: EnjoyIcons.libraryAdd,
              tooltip: l10n.cloudAddToLibraryTooltip,
              onPressed: () => unawaited(addToLibrary()),
            )
          : null,
      providerBadge: item.provider == kProviderYoutube
          ? l10n.youtubeBadge
          : null,
      onTap: () => unawaited(handleCardTap(context)),
    );
  }
}
