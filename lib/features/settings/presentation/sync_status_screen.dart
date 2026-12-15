/// Sync queue status, last full sync time, and manual sync actions.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/signed_in_gate.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

part 'sync_queue_card.dart';
part 'sync_stats_card.dart';

enum _SyncAction { sync, retry, repullVocabulary }

class SyncStatusScreen extends ConsumerStatefulWidget {
  const SyncStatusScreen({super.key});

  @override
  ConsumerState<SyncStatusScreen> createState() => _SyncStatusScreenState();
}

class _SyncStatusScreenState extends ConsumerState<SyncStatusScreen> {
  _SyncAction? _busyAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return EnjoyPage(
      kind: EnjoyPageKind.hub,
      title: l10n.syncScreenTitle,
      showBack: true,
      body: (context, metrics) => SignedInGate(
        surface: AuthRequiredSurface.sync,
        loading: const SkeletonSettingsList(rowCount: 6),
        builder: (context, _) => _SignedInBody(
          metrics: metrics,
          busyAction: _busyAction,
          onSyncNow: () => _runAction(
            context,
            l10n,
            _SyncAction.sync,
            () => ref.read(syncCtrlProvider.notifier).triggerSync(),
          ),
          onRetryFailed: () => _runAction(
            context,
            l10n,
            _SyncAction.retry,
            () => ref
                .read(syncCtrlProvider.notifier)
                .triggerSync(resetFailed: true),
          ),
          onRepullVocabulary: () => _runAction(
            context,
            l10n,
            _SyncAction.repullVocabulary,
            () => ref.read(syncCtrlProvider.notifier).pullVocabularyFresh(),
          ),
        ),
      ),
    );
  }

  Future<void> _runAction(
    BuildContext context,
    AppLocalizations l10n,
    _SyncAction action,
    Future<SyncResult> Function() run,
  ) async {
    setState(() => _busyAction = action);
    try {
      final result = await run();
      if (!context.mounted) return;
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
    required this.onSyncNow,
    required this.onRetryFailed,
    required this.onRepullVocabulary,
  });

  final EnjoyPageMetrics metrics;
  final _SyncAction? busyAction;
  final VoidCallback onSyncNow;
  final VoidCallback onRetryFailed;
  final VoidCallback onRepullVocabulary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final snapshotAsync = ref.watch(syncQueueSnapshotProvider);
    final lastSyncAsync = ref.watch(syncLastFullSyncAtProvider);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: metrics.padding(top: 8, bottom: 64),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: _SyncStatsCard(
                  lastSyncAsync: lastSyncAsync,
                  snapshotAsync: snapshotAsync,
                  busyAction: busyAction,
                  onSyncNow: onSyncNow,
                  onRetryFailed: onRetryFailed,
                  onRepullVocabulary: onRepullVocabulary,
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 30)),
              SliverToBoxAdapter(child: EnjoyOverline(l10n.syncQueueDetails)),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
              snapshotAsync.when(
                data: (snap) =>
                    SliverToBoxAdapter(child: _SyncQueueCard(snap: snap)),
                loading: () => const SliverToBoxAdapter(
                  child: SkeletonSettingsList(rowCount: 4),
                ),
                error: (e, _) =>
                    const SliverToBoxAdapter(child: SizedBox.shrink()),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
