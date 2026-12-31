part of 'sync_status_screen.dart';

class _SyncQueueCard extends StatelessWidget {
  const _SyncQueueCard({required this.snap});

  final SyncQueueSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final number = cachedDecimalPattern(
      Localizations.localeOf(context).toString(),
    );
    final totalQueued = snap.retryablePending + snap.permanentlyFailed;
    final isTruncated =
        snap.detailItems.isNotEmpty && totalQueued > snap.detailItems.length;

    if (snap.detailItems.isEmpty) {
      return EnjoyCard(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              l10n.syncQueueEmpty,
              style: tt.bodyMedium?.copyWith(color: t.ink3),
            ),
          ),
        ),
      );
    }

    return EnjoyCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, item) in snap.detailItems.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: t.line),
            _SyncQueueItemRow(
              item: item,
              kindBadge: _kindBadge(item.entityType),
              title: _rowTitle(l10n, item),
              meta: _rowMeta(l10n, item),
              onInspectError:
                  item.error != null && item.error!.trim().isNotEmpty
                  ? () => unawaited(
                      _showSyncErrorDetailSheet(
                        context,
                        title: _rowTitle(l10n, item),
                        errorText: item.error!,
                      ),
                    )
                  : null,
            ),
          ],
          if (isTruncated) ...[
            Divider(height: 1, thickness: 1, color: t.line),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 18,
                vertical: t.space12,
              ),
              child: Text(
                l10n.syncQueueShowingCount(
                  number.format(snap.detailItems.length),
                  number.format(totalQueued),
                ),
                textAlign: TextAlign.center,
                style: tt.bodySmall?.copyWith(
                  fontSize: 12.5,
                  color: t.ink3,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _kindBadge(String entityType) => switch (entityType) {
    'recording' => 'REC',
    'vocabulary_item' || 'vocabulary' => 'VOC',
    'vocabulary_context' => 'CTX',
    'video' => 'VID',
    'audio' => 'AUD',
    'craft_entry' => 'CRF',
    'youtube_transcript' => 'TXT',
    'youtube_subscription' => 'SUB',
    _ =>
      entityType.length <= 3
          ? entityType.toUpperCase()
          : entityType.substring(0, 3).toUpperCase(),
  };

  String _rowTitle(AppLocalizations l10n, SyncQueueDetailItem item) {
    final kind = switch (item.entityType) {
      'recording' => l10n.syncEntityRecording,
      'vocabulary_item' || 'vocabulary' => l10n.syncEntityVocabulary,
      'vocabulary_context' => l10n.syncEntityVocabularyContext,
      'video' => l10n.miniPlayerMediaVideo,
      'audio' => l10n.miniPlayerMediaAudio,
      'craft_entry' => l10n.syncEntityCraftEntry,
      'youtube_transcript' => l10n.syncEntityYoutubeTranscript,
      'youtube_subscription' => l10n.syncEntityYoutubeSubscription,
      _ => item.entityType,
    };
    return '$kind · ${item.entityId}';
  }

  String _actionLabel(AppLocalizations l10n, String action) => switch (action) {
    'create' => l10n.syncActionCreate,
    'update' => l10n.syncActionUpdate,
    'delete' => l10n.syncActionDelete,
    _ => action,
  };

  String _rowMeta(AppLocalizations l10n, SyncQueueDetailItem item) {
    return '${_actionLabel(l10n, item.action)} · '
        '${l10n.syncRowRetries(item.retryCount)}';
  }
}

class _SyncQueueItemRow extends StatelessWidget {
  const _SyncQueueItemRow({
    required this.item,
    required this.kindBadge,
    required this.title,
    required this.meta,
    this.onInspectError,
  });

  final SyncQueueDetailItem item;
  final String kindBadge;
  final String title;
  final String meta;
  final VoidCallback? onInspectError;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final error = item.error?.trim();

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: t.sunk,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              kindBadge,
              style: enjoyMonoStyle(
                context,
                size: 10.5,
                weight: FontWeight.w600,
                color: t.ink2,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleMedium?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodySmall?.copyWith(fontSize: 12.5, color: t.ink3),
                ),
                if (error != null && error.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    error,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(
                      fontSize: 12,
                      color: t.danger,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: t.space12),
          EnjoyPillBadge(
            label: item.isPermanentlyFailed
                ? l10n.syncRowFailed
                : l10n.syncRowWaiting,
            emphasized: item.isPermanentlyFailed,
          ),
        ],
      ),
    );

    if (onInspectError == null) return content;
    return EnjoyPressable(
      onTap: onInspectError,
      pressedScale: 0.995,
      child: content,
    );
  }
}

Future<void> _showSyncErrorDetailSheet(
  BuildContext context, {
  required String title,
  required String errorText,
}) {
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    builder: (_) =>
        _SyncErrorDetailSheetBody(title: title, errorText: errorText),
  );
}

class _SyncErrorDetailSheetBody extends StatefulWidget {
  const _SyncErrorDetailSheetBody({
    required this.title,
    required this.errorText,
  });

  final String title;
  final String errorText;

  @override
  State<_SyncErrorDetailSheetBody> createState() =>
      _SyncErrorDetailSheetBodyState();
}

class _SyncErrorDetailSheetBodyState extends State<_SyncErrorDetailSheetBody> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.errorText));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final mq = MediaQuery.of(context);
    final compact = mq.size.width < t.breakpointCompact;
    final bottomInset = compact ? mq.padding.bottom : 0.0;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: compact ? double.infinity : t.modalMaxWidth,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: t.space20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact)
              SheetHeader(
                title: l10n.syncQueueErrorDetailTitle,
                subtitle: widget.title,
              )
            else
              Padding(
                padding: EdgeInsets.fromLTRB(
                  t.space24,
                  t.space20,
                  t.space16,
                  t.space12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.syncQueueErrorDetailTitle,
                            style: enjoyDisplayStyle(
                              context,
                              size: 22,
                              color: t.ink,
                            ),
                          ),
                          SizedBox(height: t.space4),
                          Text(
                            widget.title,
                            style: tt.bodySmall?.copyWith(color: t.ink2),
                          ),
                        ],
                      ),
                    ),
                    EnjoyIconButton(
                      icon: EnjoyIcons.close,
                      variant: EnjoyButtonVariant.ghost,
                      size: 36,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonLabel,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: t.ground,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(t.radiusMd),
                        side: BorderSide(color: t.line),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(t.space12),
                      child: SelectableText(
                        widget.errorText,
                        style: enjoyMonoStyle(
                          context,
                          size: 12.5,
                          color: t.danger,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: t.space16),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: EnjoyButton.secondary(
                      size: EnjoyButtonSize.small,
                      icon: _copied ? EnjoyIcons.check : EnjoyIcons.copy,
                      onPressed: () => unawaited(_copy()),
                      child: Text(
                        _copied ? l10n.profileCopied : l10n.lookupCopy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
