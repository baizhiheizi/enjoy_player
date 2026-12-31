import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_rebase.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_service.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/highlight_card.dart';
import 'package:enjoy_player/features/transcript/presentation/highlights_panel_view.dart';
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

class _StubClipService extends HighlightClipService {
  _StubClipService(AppDatabase db)
    : super(
        readDb: () => db,
        readRegistry: () => MediaRegistry(db),
        fileStorage: FileStorage(),
      );

  @override
  Future<HighlightClipSaveResult> saveClip({
    required String sourceMediaId,
    required String signedInUserId,
    required String language,
    String? nativeLanguage,
    required List<HighlightClipSourceCue> cues,
  }) async => HighlightClipSaveResult(
    mediaId: 'clip-1',
    durationSeconds: 4,
    cueCount: cues.length,
  );
}

MediaHighlightsApi _buildApi() => MediaHighlightsApi(
  ApiClient(
    httpClient: MockClient(
      (_) async => http.Response(
        jsonEncode({
          'id': 'hl-1',
          'cache_hit': true,
          'total_count': 4,
          'batch_size': 3,
          'groups': [
            [
              {
                'id': 'h1',
                'cue_index': 0,
                'start_ms': 1000,
                'end_ms': 3500,
                'text': 'Let me sleep on it.',
                'translation': '让我考虑一晚。',
                'reusable_chunk': 'sleep on it',
                'note': 'Delaying a choice gently.',
              },
              {
                'id': 'h2',
                'cue_index': 1,
                'start_ms': 4000,
                'end_ms': 6000,
                'text': 'Fair enough.',
                'reusable_chunk': 'Fair enough',
              },
              {
                'id': 'h3',
                'cue_index': 2,
                'start_ms': 7000,
                'end_ms': 9000,
                'text': 'Keep me posted.',
                'reusable_chunk': 'Keep me posted',
              },
            ],
            [
              {
                'id': 'h4',
                'cue_index': 3,
                'start_ms': 10000,
                'end_ms': 12000,
                'text': 'That makes sense.',
                'reusable_chunk': 'makes sense',
              },
            ],
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    ),
    getBaseUrl: () async => 'https://api.example.com',
    getAccessToken: () async => 'tok',
  ),
);

Widget _wrap(ProviderContainer container, Widget child) =>
    UncontrolledProviderScope(
      container: container,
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

void main() {
  testWidgets(
    'cycles batches, selects highlights, saves clip, and stays minimalist',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          mediaHighlightsApiProvider.overrideWithValue(_buildApi()),
          highlightClipServiceProvider.overrideWithValue(_StubClipService(db)),
          secondaryTranscriptLinesForMediaProvider('m1')
              .overrideWith((ref) => Stream.value(const <TranscriptLine>[])),
        ],
      );
      addTearDown(container.dispose);

      const lines = [
        TranscriptLine(
          text: 'Let me sleep on it.',
          startMs: 1000,
          durationMs: 2500,
        ),
        TranscriptLine(text: 'Fair enough.', startMs: 4000, durationMs: 2000),
        TranscriptLine(
          text: 'Keep me posted.',
          startMs: 7000,
          durationMs: 2000,
        ),
        TranscriptLine(
          text: 'That makes sense.',
          startMs: 10000,
          durationMs: 2000,
        ),
      ];

      await container.read(authCtrlProvider.future);
      await tester.pumpWidget(
        _wrap(
          container,
          const HighlightsPanelView(mediaId: 'm1', lines: lines),
        ),
      );
      await container
          .read(mediaHighlightsCtrlProvider('m1').notifier)
          .load(primaryLines: lines);
      await tester.pumpAndSettle();

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.textContaining('sleep on it'), findsOneWidget);
      expect(find.text('Say it my way'), findsNWidgets(3));
      expect(find.byType(Checkbox), findsNothing);
      expect(find.byType(EnjoyCheckbox), findsNothing);
      expect(find.byIcon(EnjoyIcons.lock), findsNothing);
      expect(find.textContaining('cache', findRichText: true), findsNothing);
      expect(find.textContaining('consent', findRichText: true), findsNothing);
      expect(find.textContaining('privacy', findRichText: true), findsNothing);
      expect(find.textContaining('TTL', findRichText: true), findsNothing);

      await tester.tap(find.text('Clip'));
      await tester.pumpAndSettle();
      expect(find.byType(EnjoyCheckbox), findsNWidgets(3));

      await tester.tap(find.byType(EnjoyCheckbox).first);
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Save clip'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.textContaining('That makes sense.'), findsOneWidget);

      await tester.tap(find.text('Save clip'));
      await tester.pumpAndSettle();
      expect(find.text('Saved clip to your library.'), findsOneWidget);
      expect(find.byType(EnjoyCheckbox), findsNothing);
    },
  );

  testWidgets('hides Clip toggle and checkboxes when canSaveClip is false', (
    tester,
  ) async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
        mediaHighlightsApiProvider.overrideWithValue(_buildApi()),
        highlightClipServiceProvider.overrideWithValue(_StubClipService(db)),
        secondaryTranscriptLinesForMediaProvider('m2')
            .overrideWith((ref) => Stream.value(const <TranscriptLine>[])),
      ],
    );
    addTearDown(container.dispose);

    const lines = [
      TranscriptLine(
        text: 'Let me sleep on it.',
        startMs: 1000,
        durationMs: 2500,
      ),
    ];

    await container.read(authCtrlProvider.future);
    await tester.pumpWidget(
      _wrap(
        container,
        const HighlightsPanelView(
          mediaId: 'm2',
          lines: lines,
          canSaveClip: false,
        ),
      ),
    );
    await container
        .read(mediaHighlightsCtrlProvider('m2').notifier)
        .load(primaryLines: lines);
    await tester.pumpAndSettle();

    expect(find.text('Clip'), findsNothing);
    expect(find.byType(EnjoyCheckbox), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
  });

  testWidgets(
    'highlights reusable chunk accurately after Unicode length-expanding char',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        _wrap(
          container,
          HighlightCard(
            item: const MediaHighlightItem(
              id: 'h-unicode',
              cueIndex: 0,
              startMs: 1000,
              endMs: 3000,
              text: '\u0130stanbul sleep on it',
              reusableChunk: 'SLEEP ON IT',
            ),
            selected: false,
            onToggleSelected: () {},
            onJump: () {},
            onRemix: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final richText = tester
          .widgetList<RichText>(find.byType(RichText))
          .firstWhere(
            (w) => w.text.toPlainText() == '\u0130stanbul sleep on it',
          );
      final rootSpan = richText.text as TextSpan;
      final leafSpans = <TextSpan>[];
      void collect(TextSpan span) {
        final kids = span.children;
        if (kids == null || kids.isEmpty) {
          leafSpans.add(span);
          return;
        }
        for (final kid in kids) {
          if (kid is TextSpan) collect(kid);
        }
      }

      collect(rootSpan);
      final highlighted = leafSpans.firstWhere(
        (span) => span.style?.fontWeight == FontWeight.w600,
      );
      expect(highlighted.text, 'sleep on it');
    },
  );
}
