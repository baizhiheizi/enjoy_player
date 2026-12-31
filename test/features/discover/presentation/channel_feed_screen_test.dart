import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/domain/youtube_subscription_source.dart';
import 'package:enjoy_player/features/discover/application/discover_feed_join.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/domain/discover_channel.dart';
import 'package:enjoy_player/features/discover/domain/feed_entry.dart';
import 'package:enjoy_player/features/discover/presentation/channel_feed_screen.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fakes/fakes.dart';

const _channelId = 'UC_sub_001';
const _otherChannelId = 'UC_sub_002';

final _subscriptions = [
  DiscoverChannel(
    channelId: _channelId,
    displayName: 'TED',
    source: YoutubeSubscriptionSource.recommended,
    subscribedAt: DateTime.utc(2024, 1, 1),
  ),
  DiscoverChannel(
    channelId: _otherChannelId,
    displayName: 'Other Channel',
    source: YoutubeSubscriptionSource.recommended,
    subscribedAt: DateTime.utc(2024, 1, 1),
  ),
];

final _entries = [
  FeedEntry(
    videoId: 'vid_001',
    channelId: _channelId,
    title: 'First video',
    publishedAt: DateTime.utc(2024, 1, 1),
  ),
  FeedEntry(
    videoId: 'vid_002',
    channelId: _channelId,
    title: 'Second video',
    publishedAt: DateTime.utc(2024, 1, 2),
  ),
  FeedEntry(
    videoId: 'vid_003',
    channelId: _channelId,
    title: 'Third video',
    publishedAt: DateTime.utc(2024, 1, 3),
  ),
];

late AppDatabase _db;
late FakeDiscoverRepository _repo;

Widget _wrap({
  required Stream<List<DiscoverChannel>> subscriptions,
  required Stream<List<FeedEntry>> channelFeed,
  bool useRealRepo = true,
  List<Override> extraOverrides = const <Override>[],
}) {
  _repo = FakeDiscoverRepository(
    _db,
    libraryRepository: MediaLibraryRepository(_db, FileStorage()),
    subscriptionsStream: Stream.value(_subscriptions),
    channelFeedStream: Stream.value(_entries),
  );
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(_db),
      if (useRealRepo) discoverRepositoryProvider.overrideWithValue(_repo),
      discoverSubscriptionsProvider.overrideWith((ref) => subscriptions),
      discoverChannelFeedItemsProvider.overrideWith(
        (ref, channelId) => channelFeed.map(
          (entries) => projectDiscoverFeedItems(
            entries,
            const <String>{},
            const <DiscoverChannel>[],
          ),
        ),
      ),
      ...extraOverrides,
    ],
    child: const MaterialApp(
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ChannelFeedScreen(channelId: _channelId)),
    ),
  );
}

void main() {
  setUpAll(() {
    _db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDownAll(() async {
    await _db.close();
  });

  group('ChannelFeedScreen', () {
    testWidgets('renders the channel display name from subscriptions stream', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(_subscriptions),
          channelFeed: Stream.value(_entries),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TED'), findsWidgets);
    });

    testWidgets(
      'renders the raw channelId when no matching subscription exists',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            subscriptions: Stream.value(<DiscoverChannel>[]),
            channelFeed: Stream.value(_entries),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(_channelId), findsWidgets);
      },
    );

    testWidgets('shows loading skeleton grid while channel feed is pending', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(_subscriptions),
          channelFeed: const Stream<List<FeedEntry>>.empty(),
        ),
      );
      await tester.pump();

      expect(find.byType(SkeletonMediaGrid), findsOneWidget);
      expect(find.byType(EnjoyRefreshIndicator), findsOneWidget);
    });

    testWidgets('shows empty state when channel feed stream emits nothing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(_subscriptions),
          channelFeed: Stream.value(<FeedEntry>[]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No videos in feed yet'), findsOneWidget);
      expect(
        find.text('Subscribe to a channel and refresh to load recent uploads.'),
        findsOneWidget,
      );
    });

    testWidgets('renders error state with Retry when channel feed errors', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(_subscriptions),
          channelFeed: Stream<List<FeedEntry>>.error(Exception('boom')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load feed'), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets(
      'renders a list of DiscoverFeedTile widgets when viewport is narrow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          _wrap(
            subscriptions: Stream.value(_subscriptions),
            channelFeed: Stream.value(_entries),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('First video'), findsOneWidget);
        expect(find.text('Second video'), findsOneWidget);
        expect(find.text('Third video'), findsOneWidget);
      },
    );

    testWidgets('the channel grid keeps tile elements across a reorder', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1080, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final feed = StreamController<List<FeedEntry>>();
      addTearDown(feed.close);
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(_subscriptions),
          channelFeed: feed.stream,
        ),
      );
      feed.add(_entries);
      await tester.pumpAndSettle();

      final first = find.byKey(const ValueKey<String>('channel-feed-vid_001'));
      final second = find.byKey(const ValueKey<String>('channel-feed-vid_002'));
      final firstElement = tester.element(first);
      expect(
        tester.getTopLeft(first).dx,
        lessThan(tester.getTopLeft(second).dx),
      );

      feed.add([_entries[1], _entries[0], _entries[2]]);
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(first).dx,
        greaterThan(tester.getTopLeft(second).dx),
      );
      expect(tester.element(first), same(firstElement));
    });

    testWidgets(
      'the unsubscribed icon button triggers repository unsubscribe',
      (tester) async {
        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const Scaffold(body: SizedBox()),
            ),
            GoRoute(
              path: '/discover',
              builder: (context, state) => const Scaffold(
                body: ChannelFeedScreen(channelId: _channelId),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(_db),
              discoverRepositoryProvider.overrideWithValue(_repo),
              discoverSubscriptionsProvider.overrideWith(
                (ref) => Stream.value(_subscriptions),
              ),
              discoverChannelFeedItemsProvider.overrideWith(
                (ref, channelId) => Stream.value(
                  projectDiscoverFeedItems(
                    _entries,
                    const <String>{},
                    const <DiscoverChannel>[],
                  ),
                ),
              ),
            ],
            child: MaterialApp.router(
              routerConfig: router,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        );
        await tester.pumpAndSettle();

        unawaited(router.push('/discover'));
        await tester.pumpAndSettle();

        final before = _repo.unsubscribeCalls;

        final unsubscribe = find.byIcon(EnjoyIcons.bellOff);
        expect(unsubscribe, findsOneWidget);

        await tester.tap(unsubscribe);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(_repo.unsubscribeCalls, before);

        await tester.tap(unsubscribe);
        await tester.pumpAndSettle();
        await tester.tap(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.text('Unsubscribe'),
              )
              .last,
        );
        await tester.pumpAndSettle();

        expect(_repo.unsubscribeCalls, before + 1);
      },
    );
  });
}
