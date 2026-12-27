import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_service.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_rebase.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 't@example.com', name: 'Test'),
  );
}

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

ApiClient _mockApiClient(MockClient client) => ApiClient(
  httpClient: client,
  getBaseUrl: () async => 'https://api.example.com',
  getAccessToken: () async => 'tok',
);

MediaHighlightsApi _sampleApi(int Function() onCall) => MediaHighlightsApi(
  _mockApiClient(
    MockClient((_) async {
      onCall();
      return http.Response(
        jsonEncode({
          'id': 'hl-set-1',
          'cache_hit': false,
          'total_count': 4,
          'batch_size': 3,
          'groups': [
            [
              {
                'id': 'h1',
                'cue_index': 0,
                'start_ms': 0,
                'end_ms': 2000,
                'text': 'One',
                'reusable_chunk': 'One',
              },
              {
                'id': 'h2',
                'cue_index': 1,
                'start_ms': 2000,
                'end_ms': 4000,
                'text': 'Two',
              },
              {
                'id': 'h3',
                'cue_index': 2,
                'start_ms': 4000,
                'end_ms': 6000,
                'text': 'Three',
              },
            ],
            [
              {
                'id': 'h4',
                'cue_index': 3,
                'start_ms': 6000,
                'end_ms': 8000,
                'text': 'Four',
              },
            ],
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  ),
);

class _StubClipService extends HighlightClipService {
  _StubClipService(AppDatabase db)
    : super(
        readDb: () => db,
        readRegistry: () => MediaRegistry(db),
        fileStorage: FileStorage(),
      );

  List<HighlightClipSourceCue>? savedCues;

  @override
  Future<HighlightClipSaveResult> saveClip({
    required String sourceMediaId,
    required String signedInUserId,
    required String language,
    String? nativeLanguage,
    required List<HighlightClipSourceCue> cues,
  }) async {
    savedCues = cues;
    return HighlightClipSaveResult(
      mediaId: 'clip-1',
      durationSeconds: 4,
      cueCount: cues.length,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'toggleOpen fetches once, cycles batches, and saves selected clip',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      var calls = 0;
      final clipService = _StubClipService(db);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          mediaHighlightsApiProvider.overrideWithValue(
            _sampleApi(() => ++calls),
          ),
          highlightClipServiceProvider.overrideWithValue(clipService),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(
        mediaHighlightsCtrlProvider('m1'),
        (_, _) {},
      );
      addTearDown(sub.close);
      await container.read(authCtrlProvider.future);
      final ctrl = container.read(mediaHighlightsCtrlProvider('m1').notifier);
      const lines = [
        TranscriptLine(text: 'One', startMs: 0, durationMs: 2000),
        TranscriptLine(text: 'Two', startMs: 2000, durationMs: 2000),
        TranscriptLine(text: 'Three', startMs: 4000, durationMs: 2000),
        TranscriptLine(text: 'Four', startMs: 6000, durationMs: 2000),
      ];

      ctrl.toggleOpen(primaryLines: lines);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(calls, 1);

      var state = container.read(mediaHighlightsCtrlProvider('m1'));
      expect(state.isOpen, isTrue);
      expect(state.currentBatch, hasLength(3));
      expect(state.displayBatchNumber, 1);

      ctrl.toggleSelection('h1');
      ctrl.nextBatch();
      state = container.read(mediaHighlightsCtrlProvider('m1'));
      expect(state.displayBatchNumber, 2);
      expect(state.currentBatch.first.id, 'h4');
      ctrl.toggleSelection('h4');

      final result = await ctrl.saveSelectedClip();
      expect(result.mediaId, 'clip-1');
      expect(clipService.savedCues, hasLength(2));
      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).selectedIds,
        isEmpty,
      );

      ctrl.nextBatch();
      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).displayBatchNumber,
        1,
      );
    },
  );

  test('signed-out load marks requiresSignIn without calling API', () async {
    var calls = 0;
    final container = ProviderContainer(
      overrides: [
        authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
        mediaHighlightsApiProvider.overrideWithValue(_sampleApi(() => ++calls)),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authCtrlProvider.future);
    final ctrl = container.read(mediaHighlightsCtrlProvider('m1').notifier);
    await ctrl.load(
      primaryLines: const [
        TranscriptLine(text: 'One', startMs: 0, durationMs: 2000),
      ],
    );

    expect(calls, 0);
    expect(
      container.read(mediaHighlightsCtrlProvider('m1')).requiresSignIn,
      isTrue,
    );
  });
}
