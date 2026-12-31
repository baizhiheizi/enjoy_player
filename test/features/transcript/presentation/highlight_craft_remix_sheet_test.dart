import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/domain/craft/craft_entry.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/transcript/presentation/highlight_craft_remix_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 't@example.com', name: 'Test'),
  );
}

class _StubCraftAiApi extends CraftAiApi {
  _StubCraftAiApi()
    : super(
        ApiClient(
          httpClient: MockClient((_) async => http.Response('{}', 200)),
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => 'tok',
        ),
      );

  @override
  Stream<CraftStreamEvent> streamCraftText({
    required String text,
    required String targetLanguage,
    String? nativeLanguage,
    String? voice,
    String? rawSourceText,
    String? contextNote,
    String? contextChunk,
    JsonMap? contextRef,
  }) async* {
    yield const CraftRewriteDoneEvent(
      inputMode: CraftInputMode.l2Polish,
      naturalText: 'Let me think it over tonight.',
      conciseText: 'I will sleep on it.',
      formalText: 'Allow me to consider this overnight.',
      highlights: [],
      tip: 'Soft and natural.',
    );
    yield const CraftAudioReadyEvent(
      variant: CraftVariant.natural,
      voice: 'v1',
      speed: 1.0,
      audioUrl: 'https://cdn.example.com/nat.mp3',
    );
    yield CraftDoneEvent(
      entry: CraftEntryModel(
        id: 'c1',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.l2Polish,
        sourceText: text,
        targetLanguage: targetLanguage,
        naturalText: 'Let me think it over tonight.',
        conciseText: 'I will sleep on it.',
        formalText: 'Allow me to consider this overnight.',
        tip: 'Soft and natural.',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
      creditsCharged: 1,
    );
  }
}

class _StubPreviewPlayer implements RecordingPreviewPlayback {
  final _playing = StreamController<bool>.broadcast();
  final _position = StreamController<Duration>.broadcast();
  final _duration = StreamController<Duration>.broadcast();
  String? _loadedPath;
  int playCalls = 0;
  int stopCalls = 0;

  @override
  String? get loadedPath => _loadedPath;

  @override
  Stream<Duration> get duration => _duration.stream;

  @override
  Stream<bool> get playing => _playing.stream;

  @override
  Stream<Duration> get position => _position.stream;

  @override
  Future<void> play(String path) async {
    playCalls++;
    _loadedPath = path;
    _playing.add(true);
  }

  @override
  Future<void> playClip(String path, Duration start, Duration end) =>
      play(path);

  @override
  Future<void> playOrPauseTake(String path) => play(path);

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> stop() async {
    stopCalls++;
    _loadedPath = null;
    _playing.add(false);
  }

  @override
  Future<void> dispose() async {
    await _playing.close();
    await _position.close();
    await _duration.close();
  }
}

void main() {
  testWidgets(
    'streams remix variants and plays/stops via RecordingPreviewPlayback',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      final cacheDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('hl_remix_cache_'),
      );
      final preview = _StubPreviewPlayer();
      addTearDown(() async {
        await preview.dispose();
        await db.close();
        if (cacheDir != null && cacheDir.existsSync()) {
          cacheDir.deleteSync(recursive: true);
        }
      });

      final cache = CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([1, 2, 3, 4], 200),
        ),
        resolveCacheDir: () async => cacheDir!,
      );
      await tester.runAsync(() async {
        final prewarmed = File(
          '${cacheDir!.path}/${cache.keyForUrl('https://cdn.example.com/nat.mp3')}.mp3',
        );
        await prewarmed.writeAsBytes([1, 2, 3, 4]);
      });

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          craftAiApiProvider.overrideWithValue(_StubCraftAiApi()),
          craftAudioCacheProvider.overrideWithValue(cache),
          recordingPreviewPlayerProvider.overrideWithValue(preview),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: HighlightCraftRemixSheet(
                mediaId: 'm1',
                item: MediaHighlightItem(
                  id: 'h1',
                  cueIndex: 0,
                  startMs: 1000,
                  endMs: 3500,
                  text: 'Let me sleep on it.',
                  reusableChunk: 'sleep on it',
                ),
              ),
            ),
          ),
        ),
      );

      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await tester.tap(find.byKey(const ValueKey('remix-quick-insert-phrase')));
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'sleep on it',
      );

      await tester.tap(find.text('Remix'));
      await tester.pumpAndSettle();

      expect(find.text('Let me think it over tonight.'), findsOneWidget);
      expect(find.text('Soft and natural.'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);

      await tester.tap(find.text('Play'));
      for (var i = 0; i < 20 && preview.playCalls == 0; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
      }
      await tester.pumpAndSettle();
      expect(preview.playCalls, 1);
      expect(find.text('Stop'), findsOneWidget);

      await tester.tap(find.text('Concise'));
      await tester.pumpAndSettle();
      expect(find.text('I will sleep on it.'), findsOneWidget);
      expect(preview.stopCalls, greaterThanOrEqualTo(1));

      await tester.pumpWidget(const SizedBox.shrink());
      expect(preview.stopCalls, greaterThanOrEqualTo(1));
    },
  );
}
