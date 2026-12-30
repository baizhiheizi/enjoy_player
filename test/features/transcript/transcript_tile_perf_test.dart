import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_cue_reveal_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/data/db/video_row_for_media_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_blur.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_empty_state.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_tile.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_panel.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_layer.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/transcript_settings_overrides.dart';

class _BlurMode extends TranscriptBlurMode {
  _BlurMode(this._initial);
  final bool _initial;

  @override
  bool build() => _initial;
}

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 't@example.com', name: 'Test'),
  );
}

void main() {
  testWidgets(
    'TranscriptLineTile skips ClipRSuperellipse and transcriptCueRevealProvider when blur is off',
    (tester) async {
      final lines = List.generate(
        40,
        (i) => TranscriptLine(
          text: 'Line $i with enough words to wrap nicely across the viewport',
          startMs: i * 1000,
          durationMs: 1000,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          transcriptBlurModeProvider.overrideWith(() => _BlurMode(false)),
          ...transcriptWordPracticeOffOverrides(),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ListView.builder(
                itemCount: lines.length,
                itemBuilder: (context, i) => TranscriptLineTile(
                  line: lines[i],
                  mediaId: 'm1',
                  secondaryText: null,
                  isActive: i == 0,
                  inEcho: false,
                  groupedInEcho: false,
                  selectable: i == 0,
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ClipRSuperellipse), findsNothing);
      for (var i = 0; i < 10; i++) {
        expect(
          container.read(
            transcriptCueRevealProvider('m1', cueIdFor(lines[i])).exists,
          ),
          isFalse,
        );
      }
    },
  );

  testWidgets(
    'TranscriptLineTile creates transcriptCueRevealProvider elements when blur is on',
    (tester) async {
      final lines = List.generate(
        8,
        (i) => TranscriptLine(
          text: 'Blur line $i',
          startMs: i * 1000,
          durationMs: 1000,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          transcriptBlurModeProvider.overrideWith(() => _BlurMode(true)),
          ...transcriptWordPracticeOffOverrides(),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ListView.builder(
                itemCount: lines.length,
                itemBuilder: (context, i) => TranscriptLineTile(
                  line: lines[i],
                  mediaId: 'm1',
                  secondaryText: null,
                  isActive: false,
                  inEcho: false,
                  groupedInEcho: false,
                  selectable: false,
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ClipRSuperellipse), findsNothing);
      expect(
        container.read(
          transcriptCueRevealProvider('m1', cueIdFor(lines.first)).exists,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'TranscriptAlignedWords skips SelectionContainer when selectable is false',
    (tester) async {
      const words = [
        TranscriptWord(
          text: 'Hello',
          startMs: 0,
          durationMs: 400,
          phones: [TranscriptPhone(phone: 'hɛˈloʊ', text: 'hɛˈloʊ')],
        ),
        TranscriptWord(
          text: 'world',
          startMs: 400,
          durationMs: 400,
          phones: [TranscriptPhone(phone: 'wɝld', text: 'wɝld')],
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(
              children: [
                TranscriptAlignedWords(
                  key: const ValueKey('non-selectable'),
                  words: words,
                  wordStyle: const TextStyle(fontSize: 16),
                  ipaStyle: const TextStyle(fontSize: 12),
                  defaultColor: Colors.black,
                  emphasize: false,
                  selectable: false,
                  onIpaTap: (_) {},
                ),
                TranscriptAlignedWords(
                  key: const ValueKey('selectable'),
                  words: words,
                  wordStyle: const TextStyle(fontSize: 16),
                  ipaStyle: const TextStyle(fontSize: 12),
                  defaultColor: Colors.black,
                  emphasize: false,
                  selectable: true,
                  onIpaTap: (_) {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('non-selectable')),
          matching: find.byType(SelectionContainer),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('selectable')),
          matching: find.byType(SelectionContainer),
        ),
        findsWidgets,
      );
    },
  );

  testWidgets(
    'TranscriptPanel ignores unrelated VideoRow field updates when provider stays same',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final epoch = DateTime.utc(2024);
      var title = 'First title';

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          transcriptLinesForMediaProvider(
            'm1',
          ).overrideWith((ref) => Stream.value(<TranscriptLine>[])),
          transcriptFetchStatusProvider('m1').overrideWith(
            (ref) => const TranscriptFetchUiState(
              status: TranscriptFetchStatus.idle,
            ),
          ),
          videoRowForMediaProvider('m1').overrideWith((ref) async {
            return VideoRow(
              createdAt: epoch,
              updatedAt: epoch,
              id: 'm1',
              vid: 'v1',
              provider: 'local',
              title: title,
              durationSeconds: 60,
              language: 'en',
            );
          }),
        ],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                const Scaffold(body: TranscriptPanel(mediaId: 'm1')),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final beforeEmpty = tester.widget<TranscriptEmptyState>(
        find.byType(TranscriptEmptyState),
      );

      title = 'Updated title';
      container.invalidate(videoRowForMediaProvider('m1'));
      await tester.pumpAndSettle();

      final afterEmpty = tester.widget<TranscriptEmptyState>(
        find.byType(TranscriptEmptyState),
      );
      expect(identical(beforeEmpty, afterEmpty), isTrue);
    },
  );

  testWidgets(
    'bench (local only): 2000-line non-blur transcript scroll',
    (tester) async {
      final lines = List.generate(
        2000,
        (i) => TranscriptLine(
          text: 'Line $i quick brown fox jumps over the lazy dog',
          startMs: i * 1000,
          durationMs: 1000,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          transcriptBlurModeProvider.overrideWith(() => _BlurMode(false)),
          ...transcriptWordPracticeOffOverrides(),
        ],
      );
      addTearDown(container.dispose);

      final sw = Stopwatch()..start();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ListView.builder(
                itemCount: lines.length,
                itemBuilder: (context, i) => TranscriptLineTile(
                  line: lines[i],
                  mediaId: 'm1',
                  secondaryText: null,
                  isActive: i == 0,
                  inEcho: false,
                  groupedInEcho: false,
                  selectable: i == 0,
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.fling(find.byType(ListView), const Offset(0, -5000), 8000);
      await tester.pumpAndSettle();
      sw.stop();

      // ignore: avoid_print
      print(
        'transcript non-blur 2000-line fling: ${sw.elapsedMilliseconds} ms',
      );
      expect(tester.takeException(), isNull);
    },
    tags: 'perf',
    skip: true,
  );
}
