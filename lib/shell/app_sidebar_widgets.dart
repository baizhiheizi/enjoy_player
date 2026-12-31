/// Auxiliary widgets for [AppSidebar]: search box, vocabulary due badge, and
/// sync status line.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/library/application/library_search_provider.dart';
import 'package:enjoy_player/features/library/application/library_search_route_guard.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
    final light = Theme.of(context).brightness == Brightness.light;
    final radius = BorderRadius.circular(t.radiusControl - 1);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Tooltip(
        message: tooltip,
        child: ListenableBuilder(
          listenable: Listenable.merge([focusNode, controller]),
          builder: (context, _) {
            final focused = focusNode.hasFocus;
            final hasText = controller.text.isNotEmpty;
            final showKeycap =
                isDesktop && searchKeys.isNotEmpty && !focused && !hasText;

            Widget? suffix;
            if (hasText) {
              suffix = Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: Center(
                  widthFactor: 1,
                  child: Tooltip(
                    message: l10n.librarySearchClear,
                    child: EnjoyPressable(
                      onTap: () {
                        controller.clear();
                        ref.read(librarySearchProvider.notifier).clear();
                      },
                      borderRadius: BorderRadius.circular(t.radiusFull),
                      semanticsLabel: l10n.librarySearchClear,
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: Center(
                          child: Icon(
                            EnjoyIcons.close,
                            size: 14,
                            color: t.ink3,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            } else if (showKeycap) {
              suffix = Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Center(
                  widthFactor: 1,
                  child: EnjoyKeycap(label: searchKeys),
                ),
              );
            }

            return DecoratedBox(
              decoration: ShapeDecoration(
                color: t.paper,
                shape: RoundedSuperellipseBorder(
                  borderRadius: radius,
                  side: BorderSide(
                    color: focused ? t.original : t.line,
                    width: focused ? 1.5 : 1,
                  ),
                ),
                shadows: light ? t.shadowLift : const [],
              ),
              child: SizedBox(
                height: 38,
                child: TextField(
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
                    suffixIcon: suffix,
                    suffixIconConstraints: const BoxConstraints(minHeight: 38),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsetsDirectional.only(end: 10),
                    isDense: true,
                  ),
                ),
              ),
            );
          },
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

    final (IconData icon, Color iconColor, Color textColor) = failed > 0
        ? (EnjoyIcons.warning, t.danger, t.danger)
        : pending > 0
        ? (EnjoyIcons.refresh, t.ink2, t.ink2)
        : (EnjoyIcons.check, t.originalInk, t.ink3);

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
                Icon(icon, size: 14, color: iconColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(fontSize: 12.5, color: textColor),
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
