import 'dart:convert';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:flutter_test/flutter_test.dart';

CraftEntryRow _row({
  required String id,
  String highlightsJson = '[]',
  String audioVariantsJson = '{}',
  String contextRefJson = '{}',
}) => CraftEntryRow(
  id: id,
  inputKind: 'text',
  inputMode: 'native_or_mixed',
  sourceText: 'hello world',
  reRewriteWaiverAvailable: false,
  sourceLanguage: 'en',
  targetLanguage: 'en-US',
  nativeLanguage: 'zh',
  naturalText: 'hello there',
  conciseText: 'hi',
  formalText: 'greetings',
  activeVariant: 'natural',
  highlightsJson: highlightsJson,
  tip: null,
  voice: null,
  audioVariantsJson: audioVariantsJson,
  alignmentJson: null,
  bestPronunciationScore: null,
  practiceCount: 0,
  contextRefJson: contextRefJson,
  deletedAt: null,
  syncStatus: 'synced',
  serverUpdatedAt: null,
  createdAt: DateTime.utc(2026, 12, 1, 9),
  updatedAt: DateTime.utc(2026, 12, 1, 9),
);

void main() {
  group('decodeCraftHighlightsJson memo', () {
    test('returns the identical list for repeated raw content', () {
      const raw = '[{"phrase":"keep at it","note":"a note"}]';
      final first = decodeCraftHighlightsJson(raw);
      final second = decodeCraftHighlightsJson(raw);
      expect(identical(first, second), isTrue);
    });

    test('decoded value matches a fresh decode oracle', () {
      const raw =
          '[{"phrase":"stay loose","note":"n1"},'
          '{"phrase":"clean vowels","note":"n2"}]';
      final decoded = decodeCraftHighlightsJson(raw);
      final oracle = decodeCraftHighlightsDynamic(
        jsonDecode(raw) as List<dynamic>,
      );
      expect(decoded, equals(oracle));
      expect(decoded.length, 2);
      expect(decoded[0].phrase, 'stay loose');
      expect(decoded[1].note, 'n2');
    });

    test('malformed content derives once and caches the empty fallback', () {
      const raw = '{"not":"a list"}';
      final first = decodeCraftHighlightsJson(raw);
      final second = decodeCraftHighlightsJson(raw);
      expect(first, isEmpty);
      expect(identical(first, second), isTrue);
    });

    test('retains up to 256 distinct entries without eviction', () {
      final first = decodeCraftHighlightsJson(
        '[{"phrase":"retain-me","note":""}]',
      );
      for (var i = 0; i < 256; i++) {
        decodeCraftHighlightsJson('[{"phrase":"retain filler $i","note":""}]');
      }
      final retained = decodeCraftHighlightsJson(
        '[{"phrase":"retain-me","note":""}]',
      );
      expect(identical(first, retained), isTrue);
    });

    test('lru eviction re-derives an equal value beyond capacity', () {
      const capacity = 512;
      final first = decodeCraftHighlightsJson(
        '[{"phrase":"evict-me","note":""}]',
      );
      for (var i = 0; i < capacity; i++) {
        decodeCraftHighlightsJson('[{"phrase":"filler $i","note":""}]');
      }
      final rederived = decodeCraftHighlightsJson(
        '[{"phrase":"evict-me","note":""}]',
      );
      expect(identical(first, rederived), isFalse);
      expect(rederived, equals(first));
    });
  });

  group('decodeCraftAudioVariantsJson memo', () {
    test('returns the identical map for repeated raw content', () {
      const raw =
          '{"natural:en-US-Ava:100":{"audio_url":"https://x/a.mp3",'
          '"duration_ms":1200,"format":"mp3"}}';
      final first = decodeCraftAudioVariantsJson(raw);
      final second = decodeCraftAudioVariantsJson(raw);
      expect(identical(first, second), isTrue);
      expect(first['natural:en-US-Ava:100']?.audioUrl, 'https://x/a.mp3');
      expect(first['natural:en-US-Ava:100']?.durationMs, 1200);
    });

    test('decoded value matches a fresh decode oracle', () {
      const raw =
          '{"concise:en-GB-Sonia:85":{"audioUrl":"https://x/b.mp3",'
          '"r2Key":"k","provider":"azure"}}';
      final decoded = decodeCraftAudioVariantsJson(raw);
      final oracle = decodeCraftAudioVariantsDynamic(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      final meta = decoded['concise:en-GB-Sonia:85']!;
      final oracleMeta = oracle['concise:en-GB-Sonia:85']!;
      expect(meta.audioUrl, oracleMeta.audioUrl);
      expect(meta.r2Key, oracleMeta.r2Key);
      expect(meta.durationMs, oracleMeta.durationMs);
      expect(meta.provider, oracleMeta.provider);
      expect(meta.format, oracleMeta.format);
      expect(decoded['concise:en-GB-Sonia:85']?.provider, 'azure');
      expect(decoded['concise:en-GB-Sonia:85']?.format, 'mp3');
    });

    test('malformed content derives once and caches the empty fallback', () {
      const raw = '"just a string"';
      final first = decodeCraftAudioVariantsJson(raw);
      final second = decodeCraftAudioVariantsJson(raw);
      expect(first, isEmpty);
      expect(identical(first, second), isTrue);
    });
  });

  group('decodeCraftContextRefJson memo', () {
    test('returns the identical map for repeated raw content', () {
      const raw = '{"mediaId":"m-1","origin":"library"}';
      final first = decodeCraftContextRefJson(raw);
      final second = decodeCraftContextRefJson(raw);
      expect(identical(first, second), isTrue);
      expect(first['mediaId'], 'm-1');
    });

    test('malformed content derives once and caches the empty fallback', () {
      const raw = '[1,2,3]';
      final first = decodeCraftContextRefJson(raw);
      final second = decodeCraftContextRefJson(raw);
      expect(first, isEmpty);
      expect(identical(first, second), isTrue);
    });
  });

  group('CraftEntryModel.fromRow decode reuse', () {
    test('repeated rows with unchanged json columns share decoded fields', () {
      final row = _row(
        id: 'e1',
        highlightsJson: '[{"phrase":"one","note":"n"}]',
        audioVariantsJson: '{"natural:v:100":{"audio_url":"https://x/v.mp3"}}',
        contextRefJson: '{"mediaId":"m"}',
      );
      final first = CraftEntryModel.fromRow(row);
      final second = CraftEntryModel.fromRow(row);
      expect(identical(first.highlights, second.highlights), isTrue);
      expect(identical(first.audioVariants, second.audioVariants), isTrue);
      expect(identical(first.contextRef, second.contextRef), isTrue);
    });

    test('a changed highlights column decodes fresh', () {
      const before = '[{"phrase":"old","note":""}]';
      const after = '[{"phrase":"new","note":""}]';
      final first = CraftEntryModel.fromRow(
        _row(id: 'e2', highlightsJson: before),
      );
      final second = CraftEntryModel.fromRow(
        _row(id: 'e2', highlightsJson: after),
      );
      expect(first.highlights.single.phrase, 'old');
      expect(second.highlights.single.phrase, 'new');
    });

    test('repeated rows produce field-equal models', () {
      final row = _row(
        id: 'e3',
        highlightsJson: '[{"phrase":"same","note":""}]',
        audioVariantsJson: '{"natural:v:100":{"audio_url":"https://x/s.mp3"}}',
        contextRefJson: '{"k":"v"}',
      );
      final first = CraftEntryModel.fromRow(row);
      final second = CraftEntryModel.fromRow(row);
      expect(first.highlights, equals(second.highlights));
      expect(first.audioVariants, equals(second.audioVariants));
      expect(first.contextRef, equals(second.contextRef));
      expect(first.id, second.id);
      expect(first.naturalText, second.naturalText);
      expect(first.createdAt, second.createdAt);
    });
  });

  group('empty raw shortcuts stay const', () {
    test('empty strings return canonical empty collections', () {
      expect(
        identical(decodeCraftHighlightsJson(''), decodeCraftHighlightsJson('')),
        isTrue,
      );
      expect(
        identical(
          decodeCraftAudioVariantsJson(''),
          decodeCraftAudioVariantsJson(''),
        ),
        isTrue,
      );
      expect(
        identical(decodeCraftContextRefJson(''), decodeCraftContextRefJson('')),
        isTrue,
      );
      expect(decodeCraftHighlightsJson(''), isEmpty);
      expect(decodeCraftAudioVariantsJson(''), isEmpty);
      expect(decodeCraftContextRefJson(''), isEmpty);
    });
  });
}
