/// Auxiliary widgets for [AppSidebar]: search box, vocabulary due badge, and
/// sync status line.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/library/application/library_search_route_guard.dart';
import 'package:enjoy_player/features/library/application/library_search_provider.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class SidebarSearchBox extends ConsumerWidget {
  const SidebarSearchBox({
    required this.focusNode,
    required this.controller,
    required this.tooltip,
    required this.searchKeys,
    super.key,
  });

  final FocusNode focusNode;
  final TextEditingController controller;
  final String tooltip;
  final String searchKeys;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;

    OutlineInputBorder searchBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(t.radiusControl - 1),
          borderSide: BorderSide(color: color, width: width),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Tooltip(
        message: tooltip,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusControl - 1),
            ),
            shadows: Theme.of(context).brightness == Brightness.light
                ? t.shadowLift
                : const [],
          ),
          child: SizedBox(
            height: 38,
            child: ListenableBuilder(
              listenable: Listenable.merge([focusNode, controller]),
              builder: (context, _) {
                final showKeycap =
                    isDesktop &&
                    searchKeys.isNotEmpty &&
                    !focusNode.hasFocus &&
                    controller.text.isEmpty;
                return TextField(
                  focusNode: focusNode,
                  controller: controller,
                  onTap: () =>
                      ensureLibraryRouteForSearch(GoRouter.of(context)),
                  onChanged: (v) =>
                      ref.read(librarySearchProvider.notifier).setQuery(v),
                  onSubmitted: (_) =>
                      ref.read(librarySearchProvider.notifier).commit(),
                  style: tt.bodyMedium?.copyWith(fontSize: 13.5, color: t.ink),
                  textAlignVertical: TextAlignVertical.center,
                  decoration: InputDecoration(
                    hintText: l10n.librarySearchHint,
                    hintStyle: tt.bodyMedium?.copyWith(
                      fontSize: 13.5,
                      color: t.ink3,
                    ),
                    prefixIcon: Icon(
                      EnjoyIcons.search,
                      color: t.ink3,
                      size: 16,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 38,
                    ),
                    suffixIcon: showKeycap
                        ? Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: Center(
                              widthFactor: 1,
                              child: EnjoyKeycap(label: searchKeys),
                            ),
                          )
                        : null,
                    suffixIconConstraints: const BoxConstraints(minHeight: 38),
                    filled: true,
                    fillColor: t.paper,
                    border: searchBorder(Colors.transparent),
                    enabledBorder: searchBorder(t.line),
                    focusedBorder: searchBorder(t.original, 1.5),
                    contentPadding: EdgeInsets.zero,
                    isDense: true,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class SidebarVocabularyDueBadge extends ConsumerWidget {
  const SidebarVocabularyDueBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(vocabularyDueCountProvider).asData?.value ?? 0;
    if (due <= 0) return const SizedBox.shrink();
    return _DueBadge(count: due);
  }
}

class _DueBadge extends StatelessWidget {
  const _DueBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: t.youSoft,
        shape: const StadiumBorder(),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: enjoyMonoStyle(
          context,
          size: 11,
          weight: FontWeight.w600,
          color: t.youInk,
          height: 1,
        ),
        maxLines: 1,
      ),
    );
  }
}

class SidebarSyncStatusLine extends ConsumerWidget {
  const SidebarSyncStatusLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final signedIn = ref.watch(authIsSignedInProvider);
    if (!signedIn) return const SizedBox.shrink();

    final (pending, failed) = ref.watch(
      syncQueueSnapshotProvider.select(
        (s) => (
          s.asData?.value.retryablePending ?? 0,
          s.asData?.value.permanentlyFailed ?? 0,
        ),
      ),
    );
    final upToDate = pending == 0 && failed == 0;
    final label = upToDate
        ? l10n.syncSettingsTileSubtitleUpToDate
        : l10n.syncSettingsTileSubtitleCounts(pending, failed);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: EnjoyPressable(
        onTap: () => context.go(AppRoutes.settingsSync),
        borderRadius: BorderRadius.circular(t.radiusControl - 1),
        child: SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Icon(
                  EnjoyIcons.check,
                  size: 14,
                  color: upToDate ? t.originalInk : t.ink3,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 12.5,
                      color: t.ink3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
