import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_bottom_nav.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _harness({
  required int selectedIndex,
  required List<EnjoyBottomNavDestination> destinations,
  required ValueChanged<int> onSelected,
}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  return MaterialApp(
    theme: ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      extensions: [EnjoyThemeTokens.build(scheme)],
    ),
    home: Scaffold(
      body: EnjoyBottomNav(
        selectedIndex: selectedIndex,
        onDestinationSelected: onSelected,
        destinations: destinations,
      ),
    ),
  );
}

List<EnjoyBottomNavDestination> _sampleDestinations() {
  return const [
    EnjoyBottomNavDestination(
      icon: EnjoyIcons.home,
      selectedIcon: EnjoyIcons.homeFill,
      label: 'Home',
    ),
    EnjoyBottomNavDestination(
      icon: EnjoyIcons.compass,
      selectedIcon: EnjoyIcons.compassFill,
      label: 'Search',
    ),
    EnjoyBottomNavDestination(
      icon: EnjoyIcons.person,
      selectedIcon: EnjoyIcons.personFill,
      label: 'Profile',
      showBadge: true,
    ),
  ];
}

void main() {
  group('EnjoyBottomNavDestination', () {
    test('defaults showBadge to false and semanticsLabel to null', () {
      const dest = EnjoyBottomNavDestination(
        icon: EnjoyIcons.home,
        selectedIcon: EnjoyIcons.homeFill,
        label: 'Home',
      );
      expect(dest.showBadge, isFalse);
      expect(dest.semanticsLabel, isNull);
      expect(dest.label, 'Home');
    });

    test('honors explicit showBadge + semanticsLabel', () {
      const dest = EnjoyBottomNavDestination(
        icon: EnjoyIcons.home,
        selectedIcon: EnjoyIcons.homeFill,
        label: 'Home',
        semanticsLabel: 'Home tab',
        showBadge: true,
      );
      expect(dest.semanticsLabel, 'Home tab');
      expect(dest.showBadge, isTrue);
    });
  });

  group('EnjoyBottomNav', () {
    testWidgets('renders one item per destination', (tester) async {
      await tester.pumpWidget(
        _harness(
          selectedIndex: 0,
          destinations: _sampleDestinations(),
          onSelected: (_) {},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EnjoyBottomNav), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Search'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
    });

    testWidgets('uses selectedIcon for the selected destination', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          selectedIndex: 1,
          destinations: _sampleDestinations(),
          onSelected: (_) {},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(EnjoyIcons.compassFill), findsOneWidget);
      expect(find.byIcon(EnjoyIcons.compass), findsNothing);
      expect(find.byIcon(EnjoyIcons.home), findsOneWidget);
      expect(find.byIcon(EnjoyIcons.person), findsOneWidget);
    });

    testWidgets('invokes onDestinationSelected with the tapped index', (
      tester,
    ) async {
      int? tapped;
      await tester.pumpWidget(
        _harness(
          selectedIndex: 0,
          destinations: _sampleDestinations(),
          onSelected: (i) => tapped = i,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(tapped, 2);
    });

    testWidgets('draws a badge when showBadge is true', (tester) async {
      await tester.pumpWidget(
        _harness(
          selectedIndex: 0,
          destinations: _sampleDestinations(),
          onSelected: (_) {},
        ),
      );
      await tester.pumpAndSettle();
      final containers = tester
          .widgetList<Container>(
            find.descendant(
              of: find.byType(EnjoyBottomNav),
              matching: find.byType(Container),
            ),
          )
          .toList();
      final hasDot = containers.any(
        (c) => c.constraints != null && c.constraints!.minWidth == 8,
      );
      expect(hasDot, isTrue);
    });

    testWidgets(
      'selected tab does not overlay a circular marker on the label',
      (tester) async {
        await tester.pumpWidget(
          _harness(
            selectedIndex: 0,
            destinations: _sampleDestinations(),
            onSelected: (_) {},
          ),
        );
        await tester.pumpAndSettle();

        final containers = tester
            .widgetList<Container>(
              find.descendant(
                of: find.byType(EnjoyBottomNav),
                matching: find.byType(Container),
              ),
            )
            .toList();
        final overlayDots = containers.where(
          (c) =>
              c.constraints != null &&
              c.constraints!.minWidth == 4 &&
              c.constraints!.minHeight == 4,
        );
        expect(overlayDots, isEmpty);
      },
    );

    testWidgets(
      'falls back to semanticsLabel -> label for Semantics container',
      (tester) async {
        const customDest = EnjoyBottomNavDestination(
          icon: EnjoyIcons.settings,
          selectedIcon: EnjoyIcons.settings,
          label: 'Settings',
          semanticsLabel: 'Settings tab',
        );
        await tester.pumpWidget(
          _harness(
            selectedIndex: 0,
            destinations: [customDest],
            onSelected: (_) {},
          ),
        );
        await tester.pumpAndSettle();
        final semantics = tester
            .widgetList<Semantics>(
              find.descendant(
                of: find.byType(EnjoyBottomNav),
                matching: find.byType(Semantics),
              ),
            )
            .toList();
        expect(
          semantics.any((s) => s.properties.label == 'Settings tab'),
          isTrue,
        );
      },
    );

    testWidgets(
      'selectedIndex out of range does not crash and renders all items',
      (tester) async {
        await tester.pumpWidget(
          _harness(
            selectedIndex: 99,
            destinations: _sampleDestinations(),
            onSelected: (_) {},
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Search'), findsOneWidget);
        expect(find.text('Profile'), findsOneWidget);
      },
    );

    testWidgets('renders in light theme without throwing', (tester) async {
      final scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF7B61FF),
        brightness: Brightness.light,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            useMaterial3: true,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          home: Scaffold(
            body: EnjoyBottomNav(
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              destinations: _sampleDestinations(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'in a bottomNavigationBar slot measures intrinsic height, not the screen',
      (tester) async {
        tester.view.physicalSize = const Size(392.7 * 3, 850.9 * 3);
        tester.view.devicePixelRatio = 3;
        tester.view.padding = const FakeViewPadding(
          left: 0,
          top: 72,
          right: 0,
          bottom: 102,
        );
        tester.view.viewPadding = const FakeViewPadding(
          left: 0,
          top: 72,
          right: 0,
          bottom: 102,
        );
        addTearDown(tester.view.reset);

        final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              useMaterial3: true,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            home: Scaffold(
              extendBody: true,
              body: Builder(
                builder: (context) => Center(
                  child: Text('pad:${MediaQuery.of(context).padding.bottom}'),
                ),
              ),
              bottomNavigationBar: EnjoyBottomNav(
                selectedIndex: 0,
                onDestinationSelected: (_) {},
                destinations: _sampleDestinations(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final navBox = tester.renderObject<RenderBox>(
          find.byType(EnjoyBottomNav),
        );
        expect(navBox.size.height, lessThan(200));
        expect(
          double.parse(
            tester
                .widget<Text>(find.textContaining('pad:'))
                .data!
                .split(':')[1],
          ),
          lessThan(200),
        );
      },
    );

    testWidgets('renders without overflow at TextScaler.linear(1.8)', (
      tester,
    ) async {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            useMaterial3: true,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(1.8),
            ),
            child: Scaffold(
              bottomNavigationBar: EnjoyBottomNav(
                selectedIndex: 0,
                onDestinationSelected: (_) {},
                destinations: _sampleDestinations(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('SemanticsAction.tap selects destination exactly once', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        final selections = <int>[];
        await tester.pumpWidget(
          _harness(
            selectedIndex: 0,
            destinations: _sampleDestinations(),
            onSelected: selections.add,
          ),
        );
        await tester.pumpAndSettle();

        final searchNode = find.semantics.byLabel('Search');
        expect(searchNode, findsOneWidget);
        final node = tester.semantics.find(find.bySemanticsLabel('Search'));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

        tester.semantics.performAction(searchNode, SemanticsAction.tap);
        await tester.pumpAndSettle();
        expect(selections, [1]);
      } finally {
        handle.dispose();
      }
    });

    testWidgets(
      'applies symmetric 6px bottom padding on 0-inset devices and honors larger insets',
      (tester) async {
        Container navContainer() => tester
            .widgetList<Container>(
              find.descendant(
                of: find.byType(EnjoyBottomNav),
                matching: find.byType(Container),
              ),
            )
            .first;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(padding: EdgeInsets.zero),
            child: _harness(
              selectedIndex: 0,
              destinations: _sampleDestinations(),
              onSelected: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(navContainer().padding?.resolve(TextDirection.ltr).bottom, 6.0);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(padding: EdgeInsets.only(bottom: 34)),
            child: _harness(
              selectedIndex: 0,
              destinations: _sampleDestinations(),
              onSelected: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(navContainer().padding?.resolve(TextDirection.ltr).bottom, 34.0);
      },
    );
  });
}
