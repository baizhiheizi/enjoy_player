part of 'sync_status_screen.dart';

class _SyncStatsCard extends StatelessWidget {
  const _SyncStatsCard({
    required this.lastSyncAsync,
    required this.snapshotAsync,
    required this.busyAction,
    required this.onSyncNow,
    required this.onRetryFailed,
    required this.onRepullVocabulary,
    required this.onRetrySnapshot,
  });

  final AsyncValue<String?> lastSyncAsync;
  final AsyncValue<SyncQueueSnapshot> snapshotAsync;
  final _SyncAction? busyAction;
  final VoidCallback onSyncNow;
  final VoidCallback onRetryFailed;
  final VoidCallback onRepullVocabulary;
  final VoidCallback onRetrySnapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return EnjoyCard(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const EnjoyIconTile(
                  icon: EnjoyIcons.cloud,
                  tone: EnjoyIconTileTone.original,
                  size: 40,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EnjoyOverline(l10n.syncScreenLastSyncLabel),
                      const SizedBox(height: 8),
                      lastSyncAsync.when(
                        data: (iso) => _lastSyncText(context, l10n, t, iso),
                        loading: () => const SizedBox(
                          height: 28,
                          width: 28,
                          child: LoadingIcon(size: 18),
                        ),
                        error: (e, _) => Text(
                          l10n.error,
                          style: enjoyDisplayStyle(
                            context,
                            size: 24,
                            color: t.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            snapshotAsync.when(
              data: (snap) => _statsAndActions(context, l10n, t, tt, snap),
              loading: () => const SkeletonSettingsList(rowCount: 2),
              error: (_, _) => ErrorState(
                message: l10n.errorGenericLoadFailed,
                onRetry: onRetrySnapshot,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lastSyncText(
    BuildContext context,
    AppLocalizations l10n,
    EnjoyThemeTokens t,
    String? iso,
  ) {
    if (iso == null || iso.isEmpty) {
      return Text(
        l10n.syncScreenLastSyncNever,
        style: enjoyDisplayStyle(context, size: 24, color: t.ink),
      );
    }
    final parsed = DateTime.tryParse(iso)?.toLocal();
    if (parsed == null) {
      return Text(
        iso,
        style: enjoyDisplayStyle(context, size: 24, color: t.ink),
      );
    }
    final locale = Localizations.localeOf(context).toString();
    final timeFmt = cachedDateFormat('Hm', locale);
    final now = DateTime.now();
    final sameDay =
        parsed.year == now.year &&
        parsed.month == now.month &&
        parsed.day == now.day;
    final dateFmt = parsed.year == now.year
        ? cachedDateFormat('MMMd', locale)
        : cachedDateFormat('yMMMd', locale);
    return Text(
      sameDay
          ? l10n.syncLastSyncToday(timeFmt.format(parsed))
          : '${dateFmt.format(parsed)} · ${timeFmt.format(parsed)}',
      style: enjoyDisplayStyle(context, size: 24, color: t.ink),
    );
  }

  Widget _statsAndActions(
    BuildContext context,
    AppLocalizations l10n,
    EnjoyThemeTokens t,
    TextTheme tt,
    SyncQueueSnapshot snap,
  ) {
    final number = cachedDecimalPattern(
      Localizations.localeOf(context).toString(),
    );

    Widget stat(String figure, String label, {bool danger = false}) =>
        Container(
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(
            color: t.ground,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: danger ? t.danger.withValues(alpha: 0.45) : t.line,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                figure,
                style: enjoyDisplayStyle(
                  context,
                  size: 30,
                  color: danger ? t.danger : t.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: tt.bodySmall?.copyWith(
                  fontSize: 13,
                  color: danger ? t.danger : t.ink3,
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: stat(
                  number.format(snap.retryablePending),
                  l10n.syncScreenStatRetryable,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: stat(
                  number.format(snap.permanentlyFailed),
                  l10n.syncScreenStatFailed,
                  danger: snap.permanentlyFailed > 0,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            EnjoyButton.brand(
              onPressed: busyAction != null ? null : onSyncNow,
              child: _buttonLabel(
                busy: busyAction == _SyncAction.sync,
                label: l10n.syncScreenSyncNow,
              ),
            ),
            EnjoyButton.secondary(
              onPressed: (busyAction != null || snap.permanentlyFailed == 0)
                  ? null
                  : onRetryFailed,
              child: _buttonLabel(
                busy: busyAction == _SyncAction.retry,
                label: l10n.syncScreenRetryFailed,
              ),
            ),
            EnjoyButton.ghost(
              onPressed: busyAction != null ? null : onRepullVocabulary,
              child: _buttonLabel(
                busy: busyAction == _SyncAction.repullVocabulary,
                label: l10n.syncScreenRepullVocabulary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buttonLabel({required bool busy, required String label}) {
    if (!busy) return Text(label);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Builder(
          builder: (ctx) => LoadingIcon(
            size: 15,
            strokeWidth: 2,
            color: IconTheme.of(ctx).color ?? EnjoyThemeTokens.of(ctx).ink2,
          ),
        ),
        const SizedBox(width: 8),
        Text(label),
      ],
    );
  }
}
