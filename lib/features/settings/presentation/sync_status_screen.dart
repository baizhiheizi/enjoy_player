/// Sync queue status, last full sync time, and manual sync actions.
library;

import 'dart:async';

import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/core/format/cached_number_format.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/network/proxy/proxy_providers.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/signed_in_gate.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_snapshot.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'sync_queue_card.dart';
part 'sync_stats_card.dart';

/// Overridable offline signal for [SyncStatusScreen] tests and host wiring.
final syncStatusOfflineProvider = Provider<bool>((ref) => false);

enum _SyncAction { sync, retry, repullVocabulary }

bool _looksOfflineError(String? error) {
  if (error == null || error.isEmpty) return false;
  final lower = error.toLowerCase();
  return lower.contains('socketexception') ||
      lower.contains('clientexception') ||
      lower.contains('timeoutexception') ||
      lower.contains('offline') ||
      lower.contains('network');
}

class SyncStatusScreen extends ConsumerStatefulWidget {
  const SyncStatusScreen({super.key});

  @override
  ConsumerState<SyncStatusScreen> createState() => _SyncStatusScreenState();
}

class _SyncStatusScreenState extends ConsumerState<SyncStatusScreen> {
  _SyncAction? _busyAction;
  bool _lastSyncHitOffline = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return EnjoyPage(
      kind: EnjoyPageKind.hub,
      title: l10n.syncScreenTitle,
      showBack: true,
      body: (context, metrics) => SignedInGate(
        surface: AuthRequiredSurface.sync,
        loading: Padding(
          padding: metrics.padding(top: 8),
          child: const SkeletonSettingsList(rowCount: 6),
        ),
        builder: (context, _) => _SignedInBody(
          metrics: metrics,
          busyAction: _busyAction,
          lastSyncHitOffline: _lastSyncHitOffline,
          onRefresh: () => _runAction(
            context,
            l10n,
            _SyncAction.sync,
            () => ref.read(syncCtrlProvider.notifier).triggerSync(),
          ),
          onSyncNow: () => unawaited(
            _runAction(
              context,
              l10n,
              _SyncAction.sync,
              () => ref.read(syncCtrlProvider.notifier).triggerSync(),
            ),
          ),
          onRetryFailed: () => unawaited(
            _runAction(
              context,
              l10n,
              _SyncAction.retry,
              () => ref
                  .read(syncCtrlProvider.notifier)
                  .triggerSync(resetFailed: true),
            ),
          ),
          onRepullVocabulary: () => unawaited(_confirmAndRepull(context, l10n)),
        ),
      ),
    );
  }

  Future<void> _confirmAndRepull(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.syncScreenRepullVocabulary,
      message: l10n.syncRepullVocabularyConfirmMessage,
      confirmLabel: l10n.syncScreenRepullVocabulary,
    );
    if (!confirmed || !context.mounted) return;
    await _runAction(
      context,
      l10n,
      _SyncAction.repullVocabulary,
      () => ref.read(syncCtrlProvider.notifier).pullVocabularyFresh(),
    );
  }

  Future<void> _runAction(
    BuildContext context,
    AppLocalizations l10n,
    _SyncAction action,
    Future<SyncResult> Function() run,
  ) async {
    if (_busyAction != null) return;
    setState(() => _busyAction = action);
    try {
      final result = await run();
      if (!context.mounted) return;
      final hitOffline =
          !result.success &&
          ((result.errors?.any(_looksOfflineError) ?? false) ||
              (result.synced == 0 && result.failed > 0));
      setState(() => _lastSyncHitOffline = hitOffline);
      if (result.success) {
        AppNotice.success(context, l10n.syncSnackSuccess);
      } else {
        AppNotice.warning(
          context,
          l10n.syncSnackIssues(result.synced, result.failed),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }
}

class _SignedInBody extends ConsumerWidget {
  const _SignedInBody({
    required this.metrics,
    required this.busyAction,
    required this.lastSyncHitOffline,
    required this.onRefresh,
    required this.onSyncNow,
    required this.onRetryFailed,
    required this.onRepullVocabulary,
  });

  final EnjoyPageMetrics metrics;
  final _SyncAction? busyAction;
  final bool lastSyncHitOffline;
  final Future<void> Function() onRefresh;
  final VoidCallback onSyncNow;
  final VoidCallback onRetryFailed;
  final VoidCallback onRepullVocabulary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final snapshotAsync = ref.watch(syncQueueSnapshotProvider);
    final lastSyncAsync = ref.watch(syncLastFullSyncAtProvider);
    final offlineOverride = ref.watch(syncStatusOfflineProvider);
    final proxyBlocked = ref
        .watch(systemProxyCoordinatorProvider)
        .current
        .blocked;
    final queueHasOfflineError =
        snapshotAsync.value?.detailItems.any(
          (item) => !item.isPermanentlyFailed && _looksOfflineError(item.error),
        ) ??
        false;
    final showOfflineCallout =
        offlineOverride ||
        proxyBlocked ||
        lastSyncHitOffline ||
        queueHasOfflineError;

    return EnjoyRefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: metrics.padding(top: 16, bottom: 64),
            sliver: SliverMainAxisGroup(
              slivers: [
                if (showOfflineCallout) ...[
                  SliverToBoxAdapter(
                    child: _SyncOfflineCallout(message: l10n.syncOfflineNotice),
                  ),
                  SliverToBoxAdapter(child: SizedBox(height: t.space16)),
                ],
                SliverToBoxAdapter(
                  child: _SyncStatsCard(
                    lastSyncAsync: lastSyncAsync,
                    snapshotAsync: snapshotAsync,
                    busyAction: busyAction,
                    onSyncNow: onSyncNow,
                    onRetryFailed: onRetryFailed,
                    onRepullVocabulary: onRepullVocabulary,
                    onRetrySnapshot: () =>
                        ref.invalidate(syncQueueSnapshotProvider),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 30)),
                if (!snapshotAsync.hasError || snapshotAsync.value != null) ...[
                  SliverToBoxAdapter(
                    child: EnjoyOverline(l10n.syncQueueDetails),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  snapshotAsync.when(
                    data: (snap) =>
                        SliverToBoxAdapter(child: _SyncQueueCard(snap: snap)),
                    loading: () => const SliverToBoxAdapter(
                      child: SkeletonSettingsList(rowCount: 4),
                    ),
                    error: (_, _) =>
                        const SliverToBoxAdapter(child: SizedBox.shrink()),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncOfflineCallout extends StatelessWidget {
  const _SyncOfflineCallout({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusLg),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: t.space16,
          vertical: t.space12,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(EnjoyIcons.cloudOff, size: 18, color: t.ink2),
            SizedBox(width: t.space12),
            Expanded(
              child: Text(
                message,
                style: tt.bodySmall?.copyWith(color: t.ink2, height: 1.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
