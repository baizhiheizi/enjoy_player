import 'dart:ui' show PointerDeviceKind;

import 'package:enjoy_player/core/interaction/horizontal_drag_scroll_behavior.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/domain/youtube_subscription_source.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/domain/discover_channel.dart';
import 'package:enjoy_player/features/discover/domain/recommended_channel.dart';
import 'package:enjoy_player/features/discover/presentation/discover_channel_filter_strip.dart';
import 'package:enjoy_player/features/discover/presentation/discover_recommended_avatar_strip.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _channelId = 'UCAuUUnT6oDeKwE6v1NGQxug';

const _recommended = [
  RecommendedChannel(
    channelId: _channelId,
    name: 'TED',
    handle: '@TED',
    language: 'en',
  ),
  RecommendedChannel(
    channelId: 'UCtestchannel0002',
    name: 'BBC',
    handle: '@BBC',
    language: 'en',
  ),
];

Widget _localized(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

Finder _horizontalDragScrollConfiguration() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is ScrollConfiguration &&
        widget.behavior is HorizontalDragScrollBehavior,
  );
}

Future<void> _expectMouseDragScrolls(WidgetTester tester) async {
  final list = tester.widget<ListView>(find.byType(ListView));
  final scrollbar = tester.widget<Scrollbar>(find.byType(Scrollbar));
  expect(scrollbar.controller, same(list.controller));
  expect(scrollbar.interactive, isTrue);
  expect(list.controller!.offset, 0);

  await tester.drag(
    find.byType(ListView),
    const Offset(-55, 0),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pumpAndSettle();

  expect(list.controller!.offset, greaterThan(0));
}

void main() {
  group('Discover horizontal strips', () {
    testWidgets('recommended avatar strip scrolls on mouse drag', (
      tester,
    ) async {
      await tester.pumpWidget(
        _localized(
          const SizedBox(
            width: 100,
            child: DiscoverRecommendedAvatarStrip(
              recommended: _recommended,
              subscribedChannelIds: {},
            ),
          ),
          overrides: [
            for (final channel in _recommended)
              recommendedChannelAvatarProvider(channel.channelId)
                  .overrideWith((ref) async => null),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(_horizontalDragScrollConfiguration(), findsOneWidget);
      await _expectMouseDragScrolls(tester);
    });

    testWidgets('channel filter strip scrolls on mouse drag', (tester) async {
      final subscribedAt = DateTime.utc(2024, 1, 1);
      final subs = [
        DiscoverChannel(
          channelId: _channelId,
          displayName: 'TED',
          source: YoutubeSubscriptionSource.recommended,
          subscribedAt: subscribedAt,
        ),
      ];

      await tester.pumpWidget(
        _localized(
          const SizedBox(width: 100, child: DiscoverChannelFilterStrip()),
          overrides: [
            discoverSubscriptionsProvider.overrideWith(
              (ref) => Stream.value(subs),
            ),
            recommendedChannelAvatarProvider(_channelId)
                .overrideWith((ref) async => null),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(_horizontalDragScrollConfiguration(), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      await _expectMouseDragScrolls(tester);
    });

    testWidgets(
      'recommended avatar strip rebuilds when subscription set changes',
      (tester) async {
        await tester.pumpWidget(
          _localized(
            const DiscoverRecommendedAvatarStrip(
              recommended: _recommended,
              subscribedChannelIds: {},
            ),
            overrides: [
              for (final channel in _recommended)
                recommendedChannelAvatarProvider(channel.channelId)
                    .overrideWith((ref) async => null),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ListView), findsOneWidget);
        expect(_horizontalDragScrollConfiguration(), findsOneWidget);

        await tester.pumpWidget(
          _localized(
            const DiscoverRecommendedAvatarStrip(
              recommended: _recommended,
              subscribedChannelIds: {_channelId},
            ),
            overrides: [
              for (final channel in _recommended)
                recommendedChannelAvatarProvider(channel.channelId)
                    .overrideWith((ref) async => null),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(_horizontalDragScrollConfiguration(), findsOneWidget);
      },
    );

    testWidgets(
      'recommended strip shows channel names and keeps add badge unclipped',
      (tester) async {
        await tester.pumpWidget(
          _localized(
            const DiscoverRecommendedAvatarStrip(
              recommended: _recommended,
              subscribedChannelIds: {},
            ),
            overrides: [
              for (final channel in _recommended)
                recommendedChannelAvatarProvider(channel.channelId)
                    .overrideWith((ref) async => null),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(DiscoverRecommendedAvatarStrip.rowHeight, 96);
        expect(find.text('TED'), findsOneWidget);
        expect(find.text('BBC'), findsOneWidget);
        final addIcons = find.byIcon(EnjoyIcons.add);
        expect(addIcons, findsNWidgets(2));
        expect(
          find.ancestor(of: addIcons.first, matching: find.byType(ClipOval)),
          findsNothing,
        );
      },
    );

    testWidgets(
      'channel filter strip renders legible unselected All glyph and bold selected channel',
      (tester) async {
        final subs = [
          DiscoverChannel(
            channelId: _channelId,
            displayName: 'TED',
            source: YoutubeSubscriptionSource.recommended,
            subscribedAt: DateTime.utc(2024, 1, 1),
          ),
        ];

        await tester.pumpWidget(
          _localized(
            const DiscoverChannelFilterStrip(inset: 24),
            overrides: [
              discoverSubscriptionsProvider.overrideWith(
                (ref) => Stream.value(subs),
              ),
              recommendedChannelAvatarProvider(_channelId)
                  .overrideWith((ref) async => null),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(EnjoyIcons.compassFill), findsOneWidget);
        await tester.tap(find.text('TED'));
        await tester.pumpAndSettle();

        final t = EnjoyThemeTokens.of(tester.element(find.text('All')));
        final allIcon = tester.widget<Icon>(find.byIcon(EnjoyIcons.compass));
        expect(allIcon.color, t.ink2);
        final tedLabel = tester.widget<Text>(find.text('TED'));
        expect(tedLabel.style?.fontWeight, FontWeight.w600);
        expect(tedLabel.style?.color, t.ink);
      },
    );
  });
}
