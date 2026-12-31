import 'dart:async';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:enjoy_player/features/library/application/library_media_provider.dart';
import 'package:enjoy_player/features/library/application/library_search_provider.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/presentation/widgets/local_library_tab_view.dart';
import 'package:enjoy_player/features/player/application/local_thumbnail_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final DateTime _ts = DateTime.utc(2024, 1, 1);

final _audioSample = Media(
  id: 'audio-1',
  kind: MediaKind.audio,
  title: 'Track',
  sourceUri: 'file:///track.mp3',
  durationMs: 60_000,
  language: 'en',
  contentHash: 'h',
  fileSize: 1024,
  createdAt: _ts,
  updatedAt: _ts,
);

final _videoSample = Media(
  id: 'video-1',
  kind: MediaKind.video,
  title: 'Clip',
  sourceUri: 'file:///clip.mp4',
  durationMs: 120_000,
  language: 'ja',
  contentHash: 'h',
  fileSize: 2048,
  createdAt: _ts,
  updatedAt: _ts,
);

bool _hasFileImageProvider(Image image) {
  final provider = image.image;
  return provider is FileImage ||
      provider is ResizeImage && provider.imageProvider is FileImage;
}

bool _isFileImage(Image image, File file) {
  final provider = image.image;
  if (provider is FileImage) return provider.file.path == file.path;
  if (provider is ResizeImage) {
    final inner = provider.imageProvider;
    return inner is FileImage && inner.file.path == file.path;
  }
  return false;
}

Widget _wrap(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      home: Scaffold(body: child),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
}

Widget _wrapWithThumbnailOverride(Widget child, Future<File?> thumb) {
  return ProviderScope(
    overrides: [localThumbnailFileProvider.overrideWith((ref, path) => thumb)],
    child: MaterialApp(
      home: Scaffold(body: child),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LocalAudioLibraryBody', () {
    testWidgets('empty items show the empty-audio placeholder', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const LocalAudioLibraryBody(
            items: <Media>[],
            searchQuery: '',
            totalInLibraryOfKind: 0,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(LocalAudioLibraryBody));
      final loc = AppLocalizations.of(ctx)!;
      expect(find.text(loc.libraryEmptyAudioTitle), findsOneWidget);
      expect(find.text(loc.libraryEmptyAudioHint), findsOneWidget);
    });

    testWidgets(
      'empty items + active search + library has audio → search empty CTA',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            const LocalAudioLibraryBody(
              items: <Media>[],
              searchQuery: 'hello',
              totalInLibraryOfKind: 3,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final ctx = tester.element(find.byType(LocalAudioLibraryBody));
        final loc = AppLocalizations.of(ctx)!;
        expect(find.text(loc.librarySearchNoMatchesTitle), findsOneWidget);
        expect(find.text(loc.librarySearchNoMatchesHint), findsOneWidget);
        expect(find.text(loc.librarySearchClear), findsOneWidget);
      },
    );

    testWidgets('non-empty items render a listview of MediaCardRow rows', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          LocalAudioLibraryBody(
            items: [_audioSample],
            searchQuery: '',
            totalInLibraryOfKind: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Track'), findsOneWidget);
    });
  });

  group('LocalVideoLibraryBody', () {
    testWidgets('empty items show the empty-video placeholder', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const LocalVideoLibraryBody(
            items: <Media>[],
            searchQuery: '',
            totalInLibraryOfKind: 0,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(LocalVideoLibraryBody));
      final loc = AppLocalizations.of(ctx)!;
      expect(find.text(loc.libraryEmptyVideoTitle), findsOneWidget);
      expect(find.text(loc.libraryEmptyVideoHint), findsOneWidget);
    });

    testWidgets(
      'empty items + active search + library has video → search empty CTA',
      (tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        container.read(librarySearchProvider.notifier)
          ..setQuery('xyz')
          ..commit();
        expect(container.read(librarySearchProvider), 'xyz');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(
                body: LocalVideoLibraryBody(
                  items: <Media>[],
                  searchQuery: 'xyz',
                  totalInLibraryOfKind: 7,
                ),
              ),
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final ctx = tester.element(find.byType(LocalVideoLibraryBody));
        final loc = AppLocalizations.of(ctx)!;
        expect(find.text(loc.librarySearchNoMatchesTitle), findsOneWidget);
        expect(find.text(loc.librarySearchClear), findsOneWidget);

        await tester.tap(find.text(loc.librarySearchClear));
        await tester.pumpAndSettle();
        expect(container.read(librarySearchProvider), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('non-empty items render a gridview of MediaCardTile tiles', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          LocalVideoLibraryBody(
            items: [_videoSample],
            searchQuery: '',
            totalInLibraryOfKind: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Clip'), findsOneWidget);
    });

    testWidgets(
      'video tile artwork resolves through the async thumbnail provider',
      (tester) async {
        final overrideFile = File('/provider-resolved-artwork.jpg');
        await tester.pumpWidget(
          _wrapWithThumbnailOverride(
            LocalVideoLibraryBody(
              items: [
                Media(
                  id: 'video-thumb',
                  kind: MediaKind.video,
                  title: 'Clipped',
                  sourceUri: 'file:///clip.mp4',
                  thumbnailPath: '/nonexistent/on-disk.jpg',
                  durationMs: 120_000,
                  language: 'ja',
                  contentHash: 'h',
                  fileSize: 2048,
                  createdAt: _ts,
                  updatedAt: _ts,
                ),
              ],
              searchQuery: '',
              totalInLibraryOfKind: 1,
            ),
            Future.value(overrideFile),
          ),
        );
        await tester.pumpAndSettle();

        final image = tester.widgetList<Image>(
          find.byWidgetPredicate(
            (w) => w is Image && _isFileImage(w, overrideFile),
          ),
        );
        expect(image, hasLength(1));
      },
    );

    testWidgets(
      'video tile shows the fallback while the async resolve is pending',
      (tester) async {
        final pending = Completer<File?>();
        await tester.pumpWidget(
          _wrapWithThumbnailOverride(
            LocalVideoLibraryBody(
              items: [
                Media(
                  id: 'video-thumb',
                  kind: MediaKind.video,
                  title: 'Clipped',
                  sourceUri: 'file:///clip.mp4',
                  thumbnailPath: '/nonexistent/on-disk.jpg',
                  durationMs: 120_000,
                  language: 'ja',
                  contentHash: 'h',
                  fileSize: 2048,
                  createdAt: _ts,
                  updatedAt: _ts,
                ),
              ],
              searchQuery: '',
              totalInLibraryOfKind: 1,
            ),
            pending.future,
          ),
        );
        await tester.pump();

        expect(
          find.byWidgetPredicate((w) => w is Image && _hasFileImageProvider(w)),
          findsNothing,
        );
      },
    );
  });

  group('LocalLibraryTabView totals', () {
    testWidgets(
      'count-preserving library changes do not rebuild the tab bodies',
      (tester) async {
        final counts = StreamController<({int audio, int video})>();
        final tabController = TabController(length: 2, vsync: tester);
        addTearDown(() async {
          tabController.dispose();
          await counts.close();
        });

        Media videoWith() => Media(
          id: 'video-1',
          kind: MediaKind.video,
          title: 'Clip',
          sourceUri: 'file:///clip.mp4',
          durationMs: 120_000,
          language: 'ja',
          contentHash: 'h',
          fileSize: 2048,
          createdAt: _ts,
          updatedAt: _ts,
        );

        var videoCount = 1;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              libraryKindCountsProvider.overrideWith((ref) {
                return counts.stream.map((_) => (audio: 0, video: videoCount));
              }),
              libraryFilteredListsProvider.overrideWith(
                (ref) => Stream.value((audio: <Media>[], video: [videoWith()])),
              ),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: LocalLibraryTabView(tabController: tabController),
              ),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        );
        counts.add((audio: 0, video: videoCount));
        await tester.pumpAndSettle();

        final before = tester.widget<LocalVideoLibraryBody>(
          find.byType(LocalVideoLibraryBody),
        );

        counts.add((audio: 0, video: videoCount));
        await tester.pumpAndSettle();

        final after = tester.widget<LocalVideoLibraryBody>(
          find.byType(LocalVideoLibraryBody),
        );
        expect(
          identical(before, after),
          isTrue,
          reason:
              'a syncStatus flip keeps both counts; the tab bodies must '
              'not rebuild',
        );

        videoCount = 2;
        counts.add((audio: 0, video: videoCount));
        await tester.pumpAndSettle();

        final grown = tester.widget<LocalVideoLibraryBody>(
          find.byType(LocalVideoLibraryBody),
        );
        expect(identical(before, grown), isFalse);
        expect(grown.totalInLibraryOfKind, 2);
      },
    );

    testWidgets(
      'audio rows and video tiles retain their elements when reordered',
      (tester) async {
        Media makeMedia(String id, MediaKind kind) => Media(
          id: id,
          kind: kind,
          title: 'Item $id',
          sourceUri: 'file:///$id.mp4',
          durationMs: 60_000,
          language: 'en',
          contentHash: 'h',
          fileSize: 1024,
          createdAt: _ts,
          updatedAt: _ts,
        );
        final audioItems = [
          makeMedia('a1', MediaKind.audio),
          makeMedia('a2', MediaKind.audio),
        ];
        final videoItems = [
          makeMedia('v1', MediaKind.video),
          makeMedia('v2', MediaKind.video),
        ];

        Widget library({required bool reversed}) {
          return _wrap(
            Column(
              children: [
                SizedBox(
                  height: 300,
                  child: LocalAudioLibraryBody(
                    items: reversed ? audioItems.reversed.toList() : audioItems,
                    searchQuery: '',
                    totalInLibraryOfKind: 2,
                  ),
                ),
                SizedBox(
                  height: 300,
                  child: LocalVideoLibraryBody(
                    items: reversed ? videoItems.reversed.toList() : videoItems,
                    searchQuery: '',
                    totalInLibraryOfKind: 2,
                  ),
                ),
              ],
            ),
          );
        }

        await tester.pumpWidget(library(reversed: false));
        await tester.pumpAndSettle();

        final firstAudio = find.text('Item a1');
        final secondAudio = find.text('Item a2');
        final firstVideo = find.text('Item v1');
        final secondVideo = find.text('Item v2');
        final audioElement = tester.element(secondAudio);
        final videoElement = tester.element(secondVideo);
        expect(
          tester.getTopLeft(secondAudio).dy,
          greaterThan(tester.getTopLeft(firstAudio).dy),
        );
        expect(
          tester.getTopLeft(secondVideo).dx,
          greaterThan(tester.getTopLeft(firstVideo).dx),
        );

        await tester.pumpWidget(library(reversed: true));
        await tester.pumpAndSettle();

        expect(
          tester.getTopLeft(secondAudio).dy,
          lessThan(tester.getTopLeft(firstAudio).dy),
        );
        expect(
          tester.getTopLeft(secondVideo).dx,
          lessThan(tester.getTopLeft(firstVideo).dx),
        );
        expect(tester.element(secondAudio), same(audioElement));
        expect(tester.element(secondVideo), same(videoElement));
      },
    );
  });
}
