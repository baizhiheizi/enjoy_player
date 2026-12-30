import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/ai/application/ai_kind_policies.dart';
import 'package:enjoy_player/features/ai/application/ai_result_cache.dart';
import 'package:enjoy_player/features/ai/domain/ai_kind.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_ipa.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_sentences.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_assessment_json.dart';
import 'package:enjoy_player/features/sync/data/sync_vocabulary_serializers.dart';
import 'package:enjoy_player/features/sync/data/sync_wire_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gated assessment readers decode >8KB JSON accurately', () async {
    final padding = List.generate(
      300,
      (i) => {
        'Word': 'w$i',
        'Offset': i * 1000,
        'Duration': 500,
        'PronunciationAssessment': {'AccuracyScore': 90.0, 'ErrorType': 'None'},
      },
    );
    final raw = jsonEncode({
      'RecognitionStatus': 'Success',
      'DisplayText': 'large',
      'NBest': [
        {
          'Display': 'large',
          'PronunciationAssessment': {
            'PronScore': 88.4,
            'AccuracyScore': 90.0,
            'FluencyScore': 87.0,
            'CompletenessScore': 100.0,
          },
          'Words': padding,
        },
      ],
    });
    expect(raw.length, greaterThan(kGatedJsonDecodeChars));

    final parsed = await tryParseStoredAssessmentGated(raw);
    expect(parsed, isNotNull);
    expect(parsed!.primaryNBest!.words, hasLength(300));
    expect(await decodeStoredPronScoreGated(raw), 88);
  });

  test(
    'gated craft alignment helpers defer >8KB decode until cached',
    () async {
      final wordsList = [
        {
          'word': 'One',
          'startMs': 0,
          'endMs': 200,
          'phones': ['w', 'ʌ', 'n'],
        },
        {
          'word': 'Two',
          'startMs': 200,
          'endMs': 400,
          'phones': ['t', 'uː'],
        },
      ];
      final hugePad = 'x' * (kGatedJsonDecodeChars + 100);
      final rawAlignment = jsonEncode([
        {...wordsList[0], 'pad': hugePad},
        wordsList[1],
      ]);
      expect(rawAlignment.length, greaterThan(kGatedJsonDecodeChars));

      final entry = CraftEntryModel(
        id: 'large-align',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: 'One. Two.',
        targetLanguage: 'en-US',
        naturalText: 'One. Two.',
        conciseText: '',
        formalText: '',
        alignmentJson: rawAlignment,
        createdAt: DateTime.utc(2026, 6, 1),
        updatedAt: DateTime.utc(2026, 6, 1),
      );

      expect(peekOrDeriveCraftAlignedWordsForEntry(entry, null), isNull);
      expect(peekOrDeriveCraftAlignedSentencesForEntry(entry), isEmpty);

      final alignedWords = await craftAlignedWordsForEntryGated(entry, null);
      final alignedSentences = await craftAlignedSentencesForEntryGated(entry);
      expect(alignedWords, hasLength(2));
      expect(alignedSentences, hasLength(2));
      expect(peekOrDeriveCraftAlignedWordsForEntry(entry, null), hasLength(2));
      expect(peekOrDeriveCraftAlignedSentencesForEntry(entry), hasLength(2));
    },
  );

  test(
    'parseCraftSseEventGated and jsonValueFromTextGated handle >8KB JSON',
    () async {
      final bigText = 'a' * (kGatedJsonDecodeChars + 200);
      final sseRaw = jsonEncode({
        'source_text': bigText,
        'input_mode': 'native_or_mixed',
      });
      expect(sseRaw.length, greaterThan(kGatedJsonDecodeChars));

      final event = await parseCraftSseEventGated('source', sseRaw);
      expect(event, isA<CraftSourceEvent>());
      expect((event! as CraftSourceEvent).sourceText.length, bigText.length);

      final wireDecoded = await jsonValueFromTextGated(sseRaw);
      expect(wireDecoded, isA<Map<String, dynamic>>());
      expect(
        (wireDecoded! as Map<String, dynamic>)['source_text'],
        hasLength(bigText.length),
      );
    },
  );

  test('AiResultCache decodes >8KB L2 payloads asynchronously', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);

    final bigValue = 'b' * (kGatedJsonDecodeChars + 200);
    final cache = AiResultCache<Map<String, dynamic>>(
      dao: db.aiCacheDao,
      l1: L1Store(capacity: 4),
      policies: defaultAiKindPolicies,
      fromJson: (json) => json,
      toJson: (value) => value,
    );
    await db.aiCacheDao.upsert(
      AiKind.translation.wire,
      'big-key',
      jsonEncode({'text': bigValue}),
      DateTime.now(),
    );

    final loaded = await cache.lookup(
      kind: AiKind.translation,
      key: 'big-key',
      loader: () async => throw StateError('must hit L2'),
    );
    expect(loaded['text'], bigValue);
  });

  test(
    'async vocabulary sync serializers decode >8KB explanation and locator',
    () async {
      final bigValue = 'v' * (kGatedJsonDecodeChars + 200);
      final bigJson = jsonEncode({'note': bigValue});
      final now = DateTime.utc(2026, 6, 1);
      final item = VocabularyItemRow(
        id: 'vi-1',
        word: 'hello',
        language: 'en',
        targetLanguage: 'zh',
        status: 'new',
        easeFactor: 2.5,
        interval: 0,
        nextReviewAt: now,
        reviewsCount: 0,
        lastReviewedAt: null,
        contextsCount: 1,
        explanation: bigJson,
        syncStatus: 'pending',
        serverUpdatedAt: null,
        createdAt: now,
        updatedAt: now,
      );
      final context = VocabularyContextRow(
        id: 'vc-1',
        vocabularyItemId: 'vi-1',
        contextText: 'hello world',
        sourceType: 'Video',
        sourceId: 'vid-1',
        locatorJson: bigJson,
        explanation: bigJson,
        syncStatus: 'pending',
        serverUpdatedAt: null,
        createdAt: now,
        updatedAt: now,
      );

      final itemMap = await prepareForSyncVocabularyItemMapAsync(item);
      final ctxMap = await prepareForSyncVocabularyContextMapAsync(context);
      expect(
        (itemMap['explanation'] as Map<String, dynamic>)['note'],
        bigValue,
      );
      expect((ctxMap['locator'] as Map<String, dynamic>)['note'], bigValue);
      expect((ctxMap['explanation'] as Map<String, dynamic>)['note'], bigValue);
    },
  );
}
