import 'dart:async';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/media_card.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/tile_overlays.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/presentation/edit_media_details.dart';
import 'package:enjoy_player/features/library/presentation/library_actions.dart';
import 'package:enjoy_player/features/library/presentation/widgets/library_media_card.dart';
import 'package:enjoy_player/features/library/presentation/widgets/library_search_field.dart';
import 'package:enjoy_player/features/library/presentation/widgets/local_library_tab_view.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fakes/fakes.dart';

const _profile = UserProfile(
  id: 'u1',
  email: 'u1@example.com',
  name: 'U1',
  learningLanguage: 'en',
);

final _sampleVideo = Media(
  id: 'vid-1',
  kind: MediaKind.video,
  title: 'Morning Podcast Clip',
  sourceUri: 'file:///clip.mp4',
  durationMs: 95000,
  language: 'en-US',
  contentHash: 'h1',
  fileSize: 1024,
  createdAt: DateTime.utc(2026, 12, 1),
  updatedAt: DateTime.utc(2026, 12, 1),
);

class _NullPlayerCtrl extends PlayerController {
  @override
  PlaybackSession? build() => null;
}

class _YoutubeRecordingRepo implements MediaLibraryRepository {
  String? lastUrl;
  String? lastLanguage;

  @override
  Future<String> importYoutubeVideo(
    String rawInput, {
    String contentLanguage = 'und',
    String? prefetchedTitle,
    String? prefetchedThumbnailUrl,
  }) async {
    lastUrl = rawInput;
    lastLanguage = contentLanguage;
    return 'yt-new';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  testWidgets(
    'YouTube import dialog disables Import when empty, pastes via ghost button, and forwards language pill',
    (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.getData') {
            return const <String, dynamic>{
              'text': 'https://youtu.be/dQw4w9WgXcQ',
            };
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final repo = _YoutubeRecordingRepo();
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  ref.watch(authCtrlProvider);
                  ref.watch(appPreferencesCtrlProvider);
                  return TextButton(
                    onPressed: () =>
                        unawaited(importYoutubeFromDialog(context, ref)),
                    child: const Text('open-yt'),
                  );
                },
              ),
            ),
          ),
          GoRoute(
            path: '/player/:mediaId',
            builder: (_, state) => Scaffold(
              body: Text('Player:${state.pathParameters['mediaId']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authCtrlProvider.overrideWith(
              () => FakeAuthCtrl.signedIn(profile: _profile),
            ),
            appPreferencesCtrlProvider.overrideWith(FakeAppPreferencesCtrl.new),
            mediaLibraryRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp.router(
            theme: buildAppTheme(Brightness.light),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            scaffoldMessengerKey: appScaffoldMessengerKey,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('open-yt'));
      await tester.pumpAndSettle();

      final importBtnBefore = tester.widget<EnjoyButton>(
        find.widgetWithText(EnjoyButton, 'Import'),
      );
      expect(importBtnBefore.onPressed, isNull);

      final desktopPasteBtn = find.widgetWithText(EnjoyButton, 'Paste');
      final desktopLangPill = find.byKey(
        const ValueKey('youtube-import-language-pill'),
      );
      expect(
        tester.getSize(desktopPasteBtn).height,
        tester.getSize(desktopLangPill).height,
      );
      expect(tester.getSize(desktopLangPill).height, 40);

      await tester.tap(
        find.byKey(const ValueKey('youtube-import-language-pill')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Japanese'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();

      final importBtnAfter = tester.widget<EnjoyButton>(
        find.widgetWithText(EnjoyButton, 'Import'),
      );
      expect(importBtnAfter.onPressed, isNotNull);

      await tester.tap(find.text('Import'));
      await tester.pumpAndSettle();

      expect(repo.lastUrl, 'https://youtu.be/dQw4w9WgXcQ');
      expect(repo.lastLanguage, 'ja-JP');
      expect(find.text('Player:yt-new'), findsOneWidget);
    },
  );

  testWidgets(
    'editMediaDetails styles language selector with paper fill, line border, and radiusControl',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appPreferencesCtrlProvider.overrideWith(FakeAppPreferencesCtrl.new),
            playerControllerProvider.overrideWith(_NullPlayerCtrl.new),
            mediaLibraryRepositoryProvider.overrideWithValue(
              _YoutubeRecordingRepo(),
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () =>
                      unawaited(editMediaDetails(context, ref, _sampleVideo)),
                  child: const Text('edit'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('edit'));
      await tester.pumpAndSettle();

      final box = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey('edit-media-language-selector')),
      );
      final ctx = tester.element(
        find.byKey(const ValueKey('edit-media-language-selector')),
      );
      final t = EnjoyThemeTokens.of(ctx);
      final decoration = box.decoration as ShapeDecoration;
      expect(decoration.color, t.paper);
      final shape = decoration.shape as RoundedSuperellipseBorder;
      expect(shape.side.color, t.line);
      expect(shape.borderRadius, BorderRadius.circular(t.radiusControl));
    },
  );

  testWidgets(
    'mobile LibraryMediaTile shows visible overflow trigger opening Edit details, Edit language, Delete and 22px language pill',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appPreferencesCtrlProvider.overrideWith(FakeAppPreferencesCtrl.new),
            playerControllerProvider.overrideWith(_NullPlayerCtrl.new),
            mediaLibraryRepositoryProvider.overrideWithValue(
              _YoutubeRecordingRepo(),
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SizedBox(
                width: 200,
                child: LibraryMediaTile(
                  media: _sampleVideo,
                  subtitle: 'Added today',
                  isVideo: true,
                  languagePlacement: MediaCardLanguagePlacement.title,
                  heroArtworkMediaId: null,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final langPill = find.byType(MediaCardTitleLanguage);
      expect(langPill, findsOneWidget);
      expect(tester.getSize(langPill).height, 22);

      final moreTrigger = find.byType(MediaCardMoreTrigger);
      expect(moreTrigger, findsOneWidget);
      expect(tester.getSize(moreTrigger), const Size(44, 44));

      await tester.tap(moreTrigger);
      await tester.pumpAndSettle();

      expect(find.text('Edit details'), findsOneWidget);
      expect(find.text('Edit language'), findsOneWidget);
      expect(find.text('Delete from library'), findsOneWidget);
    },
  );

  testWidgets(
    'mobile touch targets are 44px on LibraryMediaRow, LibrarySearchField clear, and YouTube language pill',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appPreferencesCtrlProvider.overrideWith(FakeAppPreferencesCtrl.new),
            playerControllerProvider.overrideWith(_NullPlayerCtrl.new),
            mediaLibraryRepositoryProvider.overrideWithValue(
              _YoutubeRecordingRepo(),
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Column(
                children: [
                  const LibrarySearchField(),
                  LibraryMediaRow(
                    media: _sampleVideo,
                    subtitle: 'Added today',
                    heroArtworkMediaId: null,
                  ),
                  Consumer(
                    builder: (context, ref, _) => TextButton(
                      onPressed: () =>
                          unawaited(importYoutubeFromDialog(context, ref)),
                      child: const Text('open-yt-mobile'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(LibrarySearchField)).height, 44);
      await tester.enterText(find.byType(TextField), 'clip');
      await tester.pumpAndSettle();

      final clearBtn = find.byType(EnjoyIconButton);
      expect(clearBtn, findsOneWidget);
      expect(tester.getSize(clearBtn), const Size(44, 44));

      final rowMore = find.byType(MediaCardMoreTrigger);
      expect(rowMore, findsOneWidget);
      expect(tester.getSize(rowMore), const Size(44, 44));

      await tester.tap(find.text('open-yt-mobile'));
      await tester.pumpAndSettle();

      final pill = find.byKey(const ValueKey('youtube-import-language-pill'));
      expect(pill, findsOneWidget);
      expect(tester.getSize(pill).height, greaterThanOrEqualTo(44));
      final pasteBtn = find.widgetWithText(EnjoyButton, 'Paste');
      expect(tester.getSize(pasteBtn).height, tester.getSize(pill).height);
    },
  );

  testWidgets('empty LocalVideoLibraryBody shows warm copy and Import CTA', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: LocalVideoLibraryBody(
              items: <Media>[],
              searchQuery: '',
              totalInLibraryOfKind: 0,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No videos yet'), findsOneWidget);
    expect(find.text('Import'), findsOneWidget);
  });
}
