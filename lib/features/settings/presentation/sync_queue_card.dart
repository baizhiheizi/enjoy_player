part of 'sync_status_screen.dart';

class _SyncQueueCard extends StatelessWidget {
  const _SyncQueueCard({required this.snap});

  final SyncQueueSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    if (snap.detailRows.isEmpty) {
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
      child: Column(
        children: [
          for (final (i, row) in snap.detailRows.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: t.line),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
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
                      _kindBadge(row.entityType),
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
                          _rowTitle(l10n, row),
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
                          _rowMeta(l10n, row),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.bodySmall?.copyWith(
                            fontSize: 12.5,
                            color: t.ink3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 24,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: _failed(row) ? t.ink : t.sunk,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      _failed(row) ? l10n.syncRowFailed : l10n.syncRowWaiting,
                      style: tt.labelSmall?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _failed(row) ? t.paper : t.ink2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  bool _failed(SyncQueueRow row) => row.retryCount >= 5;

  String _kindBadge(String entityType) => switch (entityType) {
    'recording' => 'REC',
    'vocabulary_item' => 'VOC',
    'video' => 'VID',
    'audio' => 'AUD',
    _ =>
      entityType.length <= 3
          ? entityType.toUpperCase()
          : entityType.substring(0, 3).toUpperCase(),
  };

  String _rowTitle(AppLocalizations l10n, SyncQueueRow row) {
    final kind = switch (row.entityType) {
      'recording' => l10n.syncEntityRecording,
      'vocabulary_item' => l10n.syncEntityVocabulary,
      'video' => l10n.miniPlayerMediaVideo,
      'audio' => l10n.miniPlayerMediaAudio,
      _ => row.entityType,
    };
    return '$kind · ${row.entityId}';
  }

  String _rowMeta(AppLocalizations l10n, SyncQueueRow row) {
    return [
      row.action,
      l10n.syncRowRetries(row.retryCount),
      if (row.error != null && row.error!.isNotEmpty) _truncate(row.error!, 60),
    ].join(' · ');
  }
}

String _truncate(String s, int max) {
  if (s.length <= max) return s;
  return '${s.substring(0, max)}…';
}
