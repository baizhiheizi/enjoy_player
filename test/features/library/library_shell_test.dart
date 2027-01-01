import 'package:enjoy_player/core/routing/library_source.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/cloud/application/cloud_providers.dart';
import 'package:enjoy_player/features/cloud/domain/cloud_sort_order.dart';
import 'package:enjoy_player/features/library/application/library_media_provider.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/presentation/library_screen.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

Widget _themedRouter({
  required GoRouter router,
  List<Override> overrides = const [],
}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      theme: ThemeData(
        colorScheme: scheme,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('library shell routing', () {
    testWidgets('/cloud redirects to library cloud source', (tester) async {
      final router = GoRouter(
        initialLocation: '/cloud',
        redirect: (_, state) {
          final loc = state.matchedLocation;
          if (loc == '/cloud' || loc.startsWith('/cloud/')) {
            return libraryRouteForSource(LibrarySource.cloud);
          }
          return null;
        },
        routes: [
          GoRoute(
            path: '/library',
            builder: (_, state) {
              final source = librarySourceFromUri(state.uri);
              return Scaffold(body: Text('library-${source.name}'));
            },
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(_themedRouter(router: router));
      await tester.pumpAndSettle();

      expect(find.text('library-cloud'), findsOneWidget);
      expect(router.state.uri.path, '/library');
      expect(router.state.uri.queryParameters['source'], 'cloud');
    });
  });

  group('LibraryScreen shell chrome', () {
    testWidgets('cloud source shows refresh and hides search', (tester) async {
      final router = GoRouter(
        initialLocation: '/library?source=cloud',
        routes: [
          GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _themedRouter(
          router: router,
          overrides: [
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            libraryFilteredListsProvider.overrideWith(
              (ref) => Stream.value((audio: <Media>[], video: <Media>[])),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Refresh this tab'), findsOneWidget);
      expect(find.text('Local'), findsOneWidget);
      expect(find.text('Cloud'), findsWidgets);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('SAVED TO YOUR ENJOY ACCOUNT'), findsOneWidget);
    });

    testWidgets('local source shows import and search on narrow width', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final router = GoRouter(
        initialLocation: '/library',
        routes: [
          GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _themedRouter(
          router: router,
          overrides: [
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            libraryFilteredListsProvider.overrideWith(
              (ref) => Stream.value((audio: <Media>[], video: <Media>[])),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Import'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('cloud refresh shares the title row on narrow widths', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final router = GoRouter(
        initialLocation: '/library?source=cloud',
        routes: [
          GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _themedRouter(
          router: router,
          overrides: [
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            libraryFilteredListsProvider.overrideWith(
              (ref) => Stream.value((audio: <Media>[], video: <Media>[])),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final titleRect = tester.getRect(find.text('Library'));
      final refreshRect = tester.getRect(find.byTooltip('Refresh this tab'));
      expect(
        (titleRect.center.dy - refreshRect.center.dy).abs(),
        lessThan(24),
        reason: 'refresh button stays aligned with Library title on row 1',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'mobile local Import button shares title row without orphan row and desktop hides Discover + duplicate / keycap',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final router = GoRouter(
          initialLocation: '/library',
          routes: [
            GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          _themedRouter(
            router: router,
            overrides: [
              authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
              libraryFilteredListsProvider.overrideWith(
                (ref) => Stream.value((audio: <Media>[], video: <Media>[])),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        final titleRect = tester.getRect(find.text('Library'));
        final importRect = tester.getRect(find.byTooltip('Import'));
        final discoverRect = tester.getRect(
          find.byKey(const ValueKey<String>('library-source-discover')),
        );
        expect(
          (titleRect.center.dy - importRect.center.dy).abs(),
          lessThan(24),
        );
        expect(
          (titleRect.center.dy - discoverRect.center.dy).abs(),
          lessThan(24),
        );

        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('library-source-discover')),
          findsNothing,
        );
        expect(find.byType(EnjoyKeycap), findsNothing);
      },
    );

    testWidgets('source toggle navigates to cloud query', (tester) async {
      final router = GoRouter(
        initialLocation: '/library',
        routes: [
          GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _themedRouter(
          router: router,
          overrides: [
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            libraryFilteredListsProvider.overrideWith(
              (ref) => Stream.value((audio: <Media>[], video: <Media>[])),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ON THIS DEVICE'), findsOneWidget);
      await tester.tap(find.text('Cloud'));
      await tester.pumpAndSettle();

      expect(router.state.uri.queryParameters['source'], 'cloud');
      expect(find.byTooltip('Refresh this tab'), findsOneWidget);
    });

    testWidgets('Discover source entry navigates to /discover', (tester) async {
      final router = GoRouter(
        initialLocation: '/library',
        routes: [
          GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
          GoRoute(
            path: '/discover',
            builder: (_, _) => const Scaffold(body: Text('discover-target')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _themedRouter(
          router: router,
          overrides: [
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            libraryFilteredListsProvider.overrideWith(
              (ref) => Stream.value((audio: <Media>[], video: <Media>[])),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('library-source-discover')),
      );
      await tester.pumpAndSettle();

      expect(find.text('discover-target'), findsOneWidget);
      expect(router.state.uri.path, '/discover');
    });

    testWidgets(
      'cloud sort menu is hidden in local source and changes order in cloud source',
      (tester) async {
        final router = GoRouter(
          initialLocation: '/library',
          routes: [
            GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          _themedRouter(
            router: router,
            overrides: [
              authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
              libraryFilteredListsProvider.overrideWith(
                (ref) => Stream.value((audio: <Media>[], video: <Media>[])),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        const sortMenuKey = ValueKey<String>('cloud-sort-menu');
        expect(find.byKey(sortMenuKey), findsNothing);

        await tester.tap(find.text('Cloud'));
        await tester.pumpAndSettle();

        expect(find.byKey(sortMenuKey), findsOneWidget);
        expect(find.text('Sort: Newest first'), findsOneWidget);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(LibraryScreen)),
          listen: false,
        );
        expect(
          container.read(cloudSortOrderProvider),
          CloudSortOrder.newestFirst,
        );

        await tester.tap(find.byKey(sortMenuKey));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Oldest first'));
        await tester.pumpAndSettle();

        expect(
          container.read(cloudSortOrderProvider),
          CloudSortOrder.oldestFirst,
        );
        expect(find.text('Sort: Oldest first'), findsOneWidget);

        await tester.tap(find.byKey(sortMenuKey));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Title (A–Z)'));
        await tester.pumpAndSettle();

        expect(container.read(cloudSortOrderProvider), CloudSortOrder.titleAsc);
        expect(find.text('Sort: Title (A–Z)'), findsOneWidget);
      },
    );

    testWidgets('cloud sort menu renders without overflow on narrow width', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final router = GoRouter(
        initialLocation: '/library?source=cloud',
        routes: [
          GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _themedRouter(
          router: router,
          overrides: [
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            libraryFilteredListsProvider.overrideWith(
              (ref) => Stream.value((audio: <Media>[], video: <Media>[])),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final sortMenu = find.byKey(const ValueKey<String>('cloud-sort-menu'));
      expect(sortMenu, findsOneWidget);
      expect(find.text('Sort: Newest first'), findsOneWidget);
      final kindSegment = find.ancestor(
        of: find.text('Video'),
        matching: find.byType(EnjoySegmentedControl<int>),
      );
      expect(
        tester.getSize(sortMenu).height,
        tester.getSize(kindSegment).height,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
