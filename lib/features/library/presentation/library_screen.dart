/// Library: unified local + cloud source shell with editorial chrome.
library;

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/routing/library_source.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_filter_pill.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/features/cloud/application/cloud_providers.dart';
import 'package:enjoy_player/features/cloud/domain/cloud_sort_order.dart';
import 'package:enjoy_player/features/cloud/presentation/cloud_library_body.dart';
import 'package:enjoy_player/features/library/application/library_media_provider.dart';
import 'package:enjoy_player/features/library/presentation/library_actions.dart';
import 'package:enjoy_player/features/library/presentation/widgets/library_search_field.dart';
import 'package:enjoy_player/features/library/presentation/widgets/local_library_tab_view.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const double _kSearchMaxWidth = 320;

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen>
    with TickerProviderStateMixin {
  late final TabController _localKindController;
  late final TabController _cloudKindController;
  final _cloudBodyKey = GlobalKey<CloudLibraryBodyState>();

  @override
  void initState() {
    super.initState();
    _localKindController = TabController(length: 2, vsync: this);
    _cloudKindController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _localKindController.dispose();
    _cloudKindController.dispose();
    super.dispose();
  }

  TabController _kindControllerFor(LibrarySource source) {
    return source == LibrarySource.local
        ? _localKindController
        : _cloudKindController;
  }

  void _setKindIndex(int index) {
    if (_localKindController.index != index) {
      _localKindController.animateTo(index);
    }
    if (_cloudKindController.index != index) {
      _cloudKindController.animateTo(index);
    }
  }

  void _setSource(BuildContext context, LibrarySource next) {
    final current = librarySourceFromUri(GoRouterState.of(context).uri);
    if (current == next) return;
    context.go(libraryRouteForSource(next));
  }

  Widget _kindSegment(
    AppLocalizations l10n,
    LibrarySource source, {
    bool compact = false,
  }) {
    final controller = _kindControllerFor(source);
    final control = _LibraryKindSegment(
      controller: controller,
      source: source,
      compact: compact,
      videoLabel: l10n.libraryTabVideo,
      audioLabel: l10n.libraryTabAudio,
      onChanged: (i) {
        if (controller.index != i) _setKindIndex(i);
      },
    );
    if (!compact) return control;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: control,
    );
  }

  Widget _cloudSortMenu(AppLocalizations l10n, double height) {
    return _CloudSortMenu(l10n: l10n, height: height);
  }

  Widget _discoverSourceButton(AppLocalizations l10n, {required bool compact}) {
    if (compact) {
      return EnjoyIconButton(
        key: const ValueKey<String>('library-source-discover'),
        icon: EnjoyIcons.compass,
        tooltip: l10n.discoverTitle,
        variant: EnjoyButtonVariant.secondary,
        onPressed: () => context.go(AppRoutes.discover),
      );
    }
    return EnjoyButton.secondary(
      key: const ValueKey<String>('library-source-discover'),
      icon: EnjoyIcons.compass,
      onPressed: () => context.go(AppRoutes.discover),
      child: Text(l10n.discoverTitle),
    );
  }

  Widget _sourceControls(
    AppLocalizations l10n,
    LibrarySource source, {
    required bool showDiscover,
  }) {
    if (!showDiscover) return _sourceSegment(l10n, source);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _sourceSegment(l10n, source),
        _discoverSourceButton(l10n, compact: false),
      ],
    );
  }

  Widget _sourceSegment(
    AppLocalizations l10n,
    LibrarySource source, {
    bool compact = false,
  }) {
    final control = EnjoySegmentedControl<LibrarySource>(
      compact: compact,
      value: source,
      segments: [
        EnjoySegment(
          value: LibrarySource.local,
          icon: EnjoyIcons.monitor,
          label: l10n.librarySourceLocal,
        ),
        EnjoySegment(
          value: LibrarySource.cloud,
          icon: EnjoyIcons.cloud,
          label: l10n.librarySourceCloud,
        ),
      ],
      onChanged: (next) => _setSource(context, next),
    );
    if (!compact) return control;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: control,
    );
  }

  Widget _sourceBody({
    required LibrarySource source,
    required bool reduceMotion,
    required EnjoyPageMetrics metrics,
  }) {
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);

    final child = switch (source) {
      LibrarySource.local => LocalLibraryTabView(
        key: const ValueKey('library-local-body'),
        tabController: _localKindController,
        horizontalInset: metrics.horizontalInset,
        paneWidth: metrics.paneWidth,
      ),
      LibrarySource.cloud => CloudLibraryBody(
        key: _cloudBodyKey,
        tabController: _cloudKindController,
        horizontalInset: metrics.horizontalInset,
        paneWidth: metrics.paneWidth,
      ),
    };

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeOutCubic,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final source = librarySourceFromUri(GoRouterState.of(context).uri);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isCloud = source == LibrarySource.cloud;

    return EnjoyPage(
      kind: EnjoyPageKind.browse,
      body: (context, metrics) {
        final inset = metrics.horizontalInset;
        final phone = metrics.paneWidth < t.breakpointCompact;
        final showSourceInHeader = metrics.paneWidth >= t.breakpointMedium;
        final showDiscover = metrics.paneWidth < t.breakpointRail;
        final kind = _kindSegment(l10n, source, compact: phone);
        const search = LibrarySearchField();

        final refreshButton = EnjoyIconButton(
          icon: EnjoyIcons.refresh,
          tooltip: l10n.cloudRefreshTooltip,
          onPressed: () => _cloudBodyKey.currentState?.refreshActiveTab(),
        );
        final importButton = phone
            ? EnjoyIconButton(
                icon: EnjoyIcons.add,
                tooltip: l10n.actionImport,
                variant: EnjoyButtonVariant.brand,
                onPressed: () => showImportChooser(context, ref),
              )
            : Builder(
                builder: (anchor) => EnjoyButton.brand(
                  icon: EnjoyIcons.add,
                  onPressed: () =>
                      showImportChooser(context, ref, anchor: anchor),
                  child: Text(l10n.actionImport),
                ),
              );

        final Widget? titleAccessory;
        final Widget trailing;
        if (showSourceInHeader) {
          titleAccessory = _sourceControls(
            l10n,
            source,
            showDiscover: showDiscover,
          );
          trailing = isCloud ? refreshButton : importButton;
        } else {
          titleAccessory = null;
          trailing = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showDiscover) ...[
                _discoverSourceButton(l10n, compact: true),
                SizedBox(width: t.space8),
              ],
              isCloud ? refreshButton : importButton,
            ],
          );
        }

        final Widget toolbar;
        if (showSourceInHeader) {
          toolbar = isCloud
              ? Row(
                  children: [
                    kind,
                    const Spacer(),
                    _cloudSortMenu(l10n, t.segmentHeight),
                  ],
                )
              : Row(
                  children: [
                    kind,
                    const Spacer(),
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: _kSearchMaxWidth,
                        ),
                        child: search,
                      ),
                    ),
                  ],
                );
        } else if (isCloud) {
          toolbar = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _sourceSegment(l10n, source, compact: phone),
              ),
              SizedBox(height: t.space8),
              Row(
                children: [
                  kind,
                  SizedBox(width: t.space8),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: _cloudSortMenu(l10n, phone ? 32 : t.segmentHeight),
                    ),
                  ),
                ],
              ),
            ],
          );
        } else {
          toolbar = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: t.space8,
                runSpacing: t.space8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _sourceSegment(l10n, source, compact: phone),
                  kind,
                ],
              ),
              const SizedBox(height: 10),
              search,
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EditorialHeader(
              metrics: metrics,
              widthMode: EditorialHeaderWidthMode.browse,
              overline: isCloud
                  ? l10n.libraryOverlineCloud
                  : l10n.libraryOverlineLocal,
              title: l10n.libraryTitle,
              titleAccessory: titleAccessory,
              trailing: trailing,
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                inset,
                phone ? 4 : 8,
                inset,
                phone ? 14 : 18,
              ),
              child: toolbar,
            ),
            Expanded(
              child: _sourceBody(
                source: source,
                reduceMotion: reduceMotion,
                metrics: metrics,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LibraryKindSegment extends ConsumerWidget {
  const _LibraryKindSegment({
    required this.controller,
    required this.source,
    required this.compact,
    required this.videoLabel,
    required this.audioLabel,
    required this.onChanged,
  });

  final TabController controller;
  final LibrarySource source;
  final bool compact;
  final String videoLabel;
  final String audioLabel;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = source == LibrarySource.local
        ? ref.watch(libraryKindCountsProvider).asData?.value
        : null;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return EnjoySegmentedControl<int>(
          compact: compact,
          value: controller.index,
          segments: [
            EnjoySegment(value: 0, label: videoLabel, count: counts?.video),
            EnjoySegment(value: 1, label: audioLabel, count: counts?.audio),
          ],
          onChanged: onChanged,
        );
      },
    );
  }
}

class _CloudSortMenu extends ConsumerWidget {
  const _CloudSortMenu({required this.l10n, required this.height});

  final AppLocalizations l10n;
  final double height;

  String _labelFor(CloudSortOrder order) => switch (order) {
    CloudSortOrder.newestFirst => l10n.cloudSortNewestFirst,
    CloudSortOrder.oldestFirst => l10n.cloudSortOldestFirst,
    CloudSortOrder.titleAsc => l10n.cloudSortTitleAsc,
    CloudSortOrder.titleDesc => l10n.cloudSortTitleDesc,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sortOrder = ref.watch(cloudSortOrderProvider);
    return EnjoyFilterMenu<CloudSortOrder>(
      key: const ValueKey<String>('cloud-sort-menu'),
      label: l10n.cloudSortLabel,
      value: sortOrder,
      active: sortOrder != CloudSortOrder.defaultOrder,
      entries: [
        for (final order in CloudSortOrder.values) (order, _labelFor(order)),
      ],
      formatLabel: l10n.cloudSortValue,
      height: height,
      onChanged: (next) =>
          ref.read(cloudSortOrderProvider.notifier).setOrder(next),
    );
  }
}
