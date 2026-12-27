import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/speech_dna_api.dart';

void main() {
  test(
    'overview sends GET with language query and decodes camelCase',
    () async {
      late http.Request captured;
      final api = SpeechDnaApi(
        ApiClient(
          httpClient: MockClient((request) async {
            captured = request;
            return http.Response(
              jsonEncode({
                'status': 'ready',
                'language': 'en-US',
                'current_samples': 12,
                'required_samples': 10,
                'focus': {
                  'phoneme': 'θ',
                  'ipa_hint': 'Place tongue between teeth.',
                  'ewma_score': 62.5,
                  'sample_count': 8,
                  'weak_words': [
                    {
                      'word': 'think',
                      'ipa': '/θɪŋk/',
                      'score': 58,
                      'recording_url': 'https://example.com/think.wav',
                    },
                  ],
                },
                'active_round': null,
                'history': [
                  {
                    'id': 'r1',
                    'target_phoneme': 'θ',
                    'status': 'completed',
                    'baseline_score': 58,
                    'retest_score': 74,
                    'delta': 16,
                    'baseline_recording_url': 'https://example.com/b.wav',
                    'retest_recording_url': 'https://example.com/a.wav',
                    'retest_sentence': 'Three thin paths.',
                    'completed_at': '2026-12-20T10:00:00Z',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
          getBaseUrl: () async => 'https://enjoy.bot',
          getAccessToken: () async => 'tok',
        ),
      );

      final result = await api.overview(language: 'en-US');

      expect(captured.method, 'GET');
      expect(captured.url.path, '/api/v1/mine/speech_dna');
      expect(captured.url.queryParameters, {'language': 'en-US'});
      expect(captured.headers['authorization'], 'Bearer tok');
      expect(result['currentSamples'], 12);
      expect(result['requiredSamples'], 10);
      expect(
        (result['focus'] as Map)['ipaHint'],
        'Place tongue between teeth.',
      );
    },
  );

  test('createRound posts language to /rounds', () async {
    late http.Request captured;
    final api = SpeechDnaApi(
      ApiClient(
        httpClient: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'id': 'round-1',
              'language': 'en-US',
              'target_phoneme': 'θ',
              'status': 'in_progress',
              'drills_json': [
                {
                  'index': 2,
                  'sentence': 'Think through it.',
                  'target_words': ['Think', 'through'],
                  'tip': 'Keep airflow steady.',
                  'completed': false,
                  'score': null,
                },
              ],
            }),
            201,
            headers: {'content-type': 'application/json'},
          );
        }),
        getBaseUrl: () async => 'https://enjoy.bot',
        getAccessToken: () async => 'tok',
      ),
    );

    final result = await api.createRound(language: 'en-US');

    expect(captured.method, 'POST');
    expect(captured.url.path, '/api/v1/mine/speech_dna/rounds');
    expect(jsonDecode(captured.body), {'language': 'en-US'});
    expect(result['id'], 'round-1');
    expect(result['targetPhoneme'], 'θ');
  });

  test('updateRound patches snake_case keys preserving drill index', () async {
    late http.Request captured;
    final api = SpeechDnaApi(
      ApiClient(
        httpClient: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({'id': 'round-1', 'status': 'completed'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        getBaseUrl: () async => 'https://enjoy.bot',
        getAccessToken: () async => 'tok',
      ),
    );

    await api.updateRound(
      'round-1',
      drillsJson: [
        {'index': 0, 'completed': true, 'score': 82},
        {'index': 3, 'completed': false},
      ],
      retestScore: 86,
      retestRecordingId: 'rec-9',
      status: 'completed',
    );

    expect(captured.method, 'PATCH');
    expect(captured.url.path, '/api/v1/mine/speech_dna/rounds/round-1');
    expect(jsonDecode(captured.body), {
      'drills_json': [
        {'index': 0, 'completed': true, 'score': 82},
        {'index': 3, 'completed': false},
      ],
      'retest_score': 86,
      'retest_recording_id': 'rec-9',
      'status': 'completed',
    });
  });

  test('ingest posts language and items to /ingest', () async {
    late http.Request captured;
    final api = SpeechDnaApi(
      ApiClient(
        httpClient: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'ingested_count': 2,
              'language': 'en-US',
              'status': 'ready',
              'current_samples': 14,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        getBaseUrl: () async => 'https://enjoy.bot',
        getAccessToken: () async => 'tok',
      ),
    );

    final result = await api.ingest(
      language: 'en-US',
      items: [
        {'phoneme': 'θ', 'word': 'think', 'score': 64},
        {'phoneme': 'θ', 'word': 'three', 'score': 71},
      ],
    );

    expect(captured.method, 'POST');
    expect(captured.url.path, '/api/v1/mine/speech_dna/ingest');
    expect(jsonDecode(captured.body), {
      'language': 'en-US',
      'items': [
        {'phoneme': 'θ', 'word': 'think', 'score': 64},
        {'phoneme': 'θ', 'word': 'three', 'score': 71},
      ],
    });
    expect(result['ingestedCount'], 2);
    expect(result['currentSamples'], 14);
  });

  test('updateRound URI-encodes special characters in round id', () async {
    late http.Request captured;
    final api = SpeechDnaApi(
      ApiClient(
        httpClient: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({'id': 'round/1?a=b#c', 'status': 'abandoned'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        getBaseUrl: () async => 'https://enjoy.bot',
        getAccessToken: () async => 'tok',
      ),
    );

    await api.updateRound('round/1?a=b#c', status: 'abandoned');

    expect(
      captured.url.toString(),
      endsWith('/api/v1/mine/speech_dna/rounds/round%2F1%3Fa%3Db%23c'),
    );
    expect(captured.url.query, isEmpty);
    expect(captured.url.fragment, isEmpty);
  });
}
