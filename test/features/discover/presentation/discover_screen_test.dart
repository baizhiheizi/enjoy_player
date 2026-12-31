import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/domain/youtube_subscription_source.dart';
import 'package:enjoy_player/features/discover/application/discover_feed_join.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/domain/discover_channel.dart';
import 'package:enjoy_player/features/discover/domain/feed_entry.dart';
import 'package:enjoy_player/features/discover/presentation/discover_screen.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fakes/fakes.dart';

const _channelId = 'UC_sub_001';

final _subscriptions = [
  DiscoverChannel(
    channelId: _channelId,
    displayName: 'TED',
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
];

/// Wraps a raw feed stream in the membership-joined shape the screens now
/// watch. The empty vid set means every tile renders "not in library", which is
/// what these tests already assumed from the old per-tile probe.
Stream<List<DiscoverFeedItem>> _feedItems(Stream<List<FeedEntry>> feed) =>
    feed.map(
      (entries) => projectDiscoverFeedItems(
        entries,
        const <String>{},
        const <DiscoverChannel>[],
      ),
    );

late AppDatabase _db;

Widget _wrap({
  required Stream<List<DiscoverChannel>> subscriptions,
  required Stream<List<FeedEntry>> timeline,
  bool refreshing = false,
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(_db),
      discoverRepositoryProvider.overrideWithValue(
        FakeDiscoverRepository(
          _db,
          libraryRepository: MediaLibraryRepository(_db, FileStorage()),
        ),
      ),
      discoverSubscriptionsProvider.overrideWith((ref) => subscriptions),
      discoverFeedItemsProvider.overrideWith((ref) => _feedItems(timeline)),
      discoverChannelFeedItemsProvider.overrideWith(
        (ref, channelId) => _feedItems(timeline),
      ),
      discoverRefreshStateProvider.overrideWith(
        () => FakeDiscoverRefreshState(refreshing: refreshing),
      ),
    ],
    child: const MaterialApp(
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: DiscoverScreen()),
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

  group('DiscoverScreen', () {
    testWidgets('shows loading skeleton while subscriptions stream pending', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: const Stream<List<DiscoverChannel>>.empty(),
          timeline: const Stream<List<FeedEntry>>.empty(),
        ),
      );
      await tester.pump();

      expect(find.byType(Skeleton), findsWidgets);
    });

    testWidgets('shows empty state when no subscriptions', (tester) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(const <DiscoverChannel>[]),
          timeline: const Stream<List<FeedEntry>>.empty(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No videos in feed yet'), findsOneWidget);
      expect(find.text('Manage channels'), findsOneWidget);
    });

    testWidgets('shows error text when subscriptions fail', (tester) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream<List<DiscoverChannel>>.error(
            Exception('db broken'),
          ),
          timeline: const Stream<List<FeedEntry>>.empty(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load subscriptions.'), findsOneWidget);
    });

    testWidgets('shows feed tiles when subscriptions + entries available', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(_subscriptions),
          timeline: Stream.value(_entries),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('First video'), findsOneWidget);
      expect(find.text('Second video'), findsOneWidget);
      expect(find.byType(SliverList), findsWidgets);
    });

    testWidgets('the feed grid keeps tile elements across a reorder', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(960, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final feed = StreamController<List<FeedEntry>>();
      addTearDown(feed.close);
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(_subscriptions),
          timeline: feed.stream,
        ),
      );
      feed.add(_entries);
      await tester.pumpAndSettle();

      final first = find.byKey(const ValueKey<String>('discover-feed-vid_001'));
      final second = find.byKey(
        const ValueKey<String>('discover-feed-vid_002'),
      );
      final firstElement = tester.element(first);
      expect(
        tester.getTopLeft(first).dx,
        lessThan(tester.getTopLeft(second).dx),
      );

      feed.add(_entries.reversed.toList());
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(first).dx,
        greaterThan(tester.getTopLeft(second).dx),
      );
      expect(tester.element(first), same(firstElement));
    });

    testWidgets('shows feed empty state when entries are empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(_subscriptions),
          timeline: Stream.value(const <FeedEntry>[]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No videos in feed yet'), findsOneWidget);
    });

    testWidgets('shows feed error retry card when feed fails', (tester) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(_subscriptions),
          timeline: Stream<List<FeedEntry>>.error(Exception('network down')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load feed'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('shows LinearProgressIndicator when refreshing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: Stream.value(_subscriptions),
          timeline: Stream.value(_entries),
          refreshing: true,
        ),
      );
      await tester.pump();

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
    });

    testWidgets('uses SkeletonMediaGrid when loading subscriptions', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          subscriptions: const Stream<List<DiscoverChannel>>.empty(),
          timeline: const Stream<List<FeedEntry>>.empty(),
        ),
      );
      await tester.pump();

      expect(find.byType(SkeletonMediaGrid), findsOneWidget);
    });

    testWidgets(
      'mobile header exposes Manage channels tune icon and stable spinner size',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrap(
            subscriptions: Stream.value(_subscriptions),
            timeline: Stream.value(_entries),
            refreshing: true,
          ),
        );
        await tester.pump();

        expect(find.byIcon(EnjoyIcons.tune), findsOneWidget);
        final spinnerSize = tester.getSize(
          find.byKey(const ValueKey('discover-refresh-spinner')),
        );
        expect(spinnerSize.width, 44);
        expect(spinnerSize.height, 44);
      },
    );
  });
}
