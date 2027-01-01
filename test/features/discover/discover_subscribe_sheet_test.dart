import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/domain/youtube_subscription_source.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/data/discover_repository.dart';
import 'package:enjoy_player/features/discover/presentation/discover_subscribe_sheet.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const _channelId = 'UCAuUUnT6oDeKwE6v1NGQxug';

String _validJsonFeed({String channelId = _channelId}) => jsonEncode({
  'version': 'https://jsonfeed.org/version/1.1',
  'title': 'Test Channel - YouTube',
  'home_page_url': 'https://www.youtube.com/channel/$channelId',
  'items': [
    {
      'id': 'https://www.youtube.com/watch?v=test1234567',
      'url': 'https://www.youtube.com/watch?v=test1234567',
      'title': 'Test Video',
      'date_published': '2026-07-10T08:00:00.000Z',
    },
  ],
});

Widget _wrap({
  required AppDatabase db,
  required DiscoverRepository repo,
  required VoidCallback onOpenSheet,
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      discoverRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp(
      scaffoldMessengerKey: appScaffoldMessengerKey,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: onOpenSheet,
            child: const Text('Open sheet'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.text('Open sheet'));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('showDiscoverSubscribeSheet', () {
    late AppDatabase db;
    late DiscoverRepository repo;

    setUp(() {
      db = AppDatabase(executor: NativeDatabase.memory());
      repo = DiscoverRepository(
        db,
        libraryRepository: MediaLibraryRepository(db, FileStorage()),
        httpClient: MockClient((request) async {
          if (request.url.toString().contains('?format=json')) {
            return http.Response(_validJsonFeed(), 200);
          }
          return http.Response('', 404);
        }),
      );
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets(
      'opens scroll-controlled sheet with input and subscribe action',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            db: db,
            repo: repo,
            onOpenSheet: () => showDiscoverSubscribeSheet(
              tester.element(find.text('Open sheet')),
            ),
          ),
        );
        await _openSheet(tester);

        expect(find.text('Subscribe to channel'), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsOneWidget);
        expect(find.text('Subscribe'), findsOneWidget);
      },
    );

    testWidgets('subscribe with valid channel id creates subscription', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          db: db,
          repo: repo,
          onOpenSheet: () => showDiscoverSubscribeSheet(
            tester.element(find.text('Open sheet')),
          ),
        ),
      );
      await _openSheet(tester);

      await tester.enterText(find.byType(TextField), _channelId);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('discover-subscribe-submit')));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      final row = await db.youtubeChannelSubscriptionDao.getByChannelId(
        _channelId,
      );
      expect(row, isNotNull);
      expect(row!.source, YoutubeSubscriptionSource.user);
      expect(row.sourceType, YoutubeSourceType.channel);
      expect(row.feedUrl, isNotNull);

      final entries = await db.youtubeFeedEntryDao.getForChannel(_channelId);
      expect(entries.length, 1);
      expect(entries.first.videoId, 'test1234567');
    });

    testWidgets('subscribe with invalid URL shows localized inline error', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          db: db,
          repo: repo,
          onOpenSheet: () => showDiscoverSubscribeSheet(
            tester.element(find.text('Open sheet')),
          ),
        ),
      );
      await _openSheet(tester);

      final submitBtn = tester.widget<EnjoyButton>(
        find.byKey(const ValueKey('discover-subscribe-submit')),
      );
      expect(submitBtn.onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'not a url');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('discover-subscribe-submit')));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(
        find.text(
          'Enter a valid YouTube channel URL, playlist URL, or @handle.',
        ),
        findsOneWidget,
      );
      expect(find.text('Not a YouTube URL or identifier'), findsNothing);
      final subs = await db.youtubeChannelSubscriptionDao.listAll();
      expect(subs, isEmpty);
    });

    testWidgets(
      'opens centered Dialog on desktop width with Paste helper and close',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrap(
            db: db,
            repo: repo,
            onOpenSheet: () => showDiscoverSubscribeSheet(
              tester.element(find.text('Open sheet')),
            ),
          ),
        );
        await _openSheet(tester);

        expect(find.byType(Dialog), findsOneWidget);
        expect(find.text('Paste'), findsOneWidget);
      },
    );

    testWidgets(
      'matches Paste and Subscribe button heights and avoids narrow-phone overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.6),
            ),
            child: _wrap(
              db: db,
              repo: repo,
              onOpenSheet: () => showDiscoverSubscribeSheet(
                tester.element(find.text('Open sheet')),
              ),
            ),
          ),
        );
        await _openSheet(tester);

        expect(tester.takeException(), isNull);
        final pasteBtn = find.widgetWithText(EnjoyButton, 'Paste');
        final subscribeBtn = find.byKey(
          const ValueKey('discover-subscribe-submit'),
        );
        expect(
          tester.getSize(pasteBtn).height,
          tester.getSize(subscribeBtn).height,
        );
      },
    );
  });
}
