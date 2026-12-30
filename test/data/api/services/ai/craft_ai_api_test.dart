import 'dart:async';
import 'dart:convert';

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('CraftAiApi SSE parser and models', () {
    test('parseCraftSseByteStream parses all 6 chunked SSE events', () async {
      final payload = [
        'event: entry_created\n',
        'data: {"id":"uuid-1","created_at":"2026-12-07T00:00:00.000000Z"}\n\n',
        'event: source\n',
        'data: {"source_text":"排期太紧","detected_language":"zh","input_mode":"native_or_mixed"}\n\n',
        'event: rewrite_done\n',
        'data: {"input_mode":"l2_polish","natural_text":"The schedule is too tight.","concise_text":"Too tight.","formal_text":"Our timeline is tight.","highlights":[{"phrase":"too tight","note":"太紧"}],"tip":"Use tight"}\n\n',
        'event: audio_ready\n',
        'data: {"variant":"natural","voice":"en-US-AvaMultilingualNeural","speed":1.0,"audio_url":"https://enjoy.bot/files/a.mp3","duration_ms":900,"cached":false}\n\n',
        'event: done\n',
        'data: {"entry":{"id":"uuid-1","input_kind":"text","input_mode":"l2_polish","source_text":"排期太紧","target_language":"en-US","natural_text":"The schedule is too tight.","concise_text":"Too tight.","formal_text":"Our timeline is tight.","active_variant":"natural","highlights":[{"phrase":"too tight","note":"太紧"}],"audio_variants":{},"practice_count":0,"context_ref":{},"created_at":"2026-12-07T00:00:00Z","updated_at":"2026-12-07T00:00:01Z"},"credits_charged":168}\n\n',
        'event: error\n',
        'data: {"error":"craft_failed","message":"Credits exhausted","status_code":402}\n\n',
      ].join();

      final controller = StreamController<List<int>>();
      final bytes = utf8.encode(payload);
      final eventsFuture = parseCraftSseByteStream(controller.stream).toList();
      for (var i = 0; i < bytes.length; i += 17) {
        final end = (i + 17) > bytes.length ? bytes.length : i + 17;
        controller.add(bytes.sublist(i, end));
      }
      await controller.close();

      final events = await eventsFuture;
      expect(events.length, 6);
      expect(events[0], isA<CraftEntryCreatedEvent>());
      expect((events[0] as CraftEntryCreatedEvent).id, 'uuid-1');
      expect((events[1] as CraftSourceEvent).sourceText, '排期太紧');
      final rewrite = events[2] as CraftRewriteDoneEvent;
      expect(rewrite.inputMode, CraftInputMode.l2Polish);
      expect(rewrite.highlights.single.phrase, 'too tight');
      final audio = events[3] as CraftAudioReadyEvent;
      expect(audio.durationMs, 900);
      final done = events[4] as CraftDoneEvent;
      expect(done.creditsCharged, 168);
      expect(done.entry.naturalText, 'The schedule is too tight.');
      final err = events[5] as CraftErrorEvent;
      expect(err.statusCode, 402);
    });

    test('resolveAudioVariant tolerates snake-to-camel voice key mangling', () {
      final entry = CraftEntryModel(
        id: 'e1',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: 'hi there',
        targetLanguage: 'en-US',
        naturalText: 'Hi there.',
        conciseText: 'Hi.',
        formalText: 'Hello there.',
        voice: 'English_expressive_narrator',
        audioVariants: const {
          'natural:EnglishExpressiveNarrator:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.bot/files/m.mp3',
          ),
        },
        createdAt: _epoch,
        updatedAt: _epoch,
      );
      final found = entry.resolveAudioVariant(
        variant: CraftVariant.natural,
        voiceOverride: 'English_expressive_narrator',
        speed: 1.0,
      );
      expect(found?.audioUrl, 'https://enjoy.bot/files/m.mp3');
    });

    test('CraftVoicesCatalog parses camelCase API payload', () {
      final catalog = CraftVoicesCatalog.fromJson({
        'voices': [
          {
            'id': 'en-US-AvaMultilingualNeural',
            'label': 'Ava',
            'locale': 'en-US',
            'provider': 'azure',
            'tier': 'default',
            'gender': 'female',
            'proRequired': false,
          },
          {
            'id': 'English_expressive_narrator',
            'label': 'Narrator',
            'locale': 'en-US',
            'provider': 'minimax',
            'tier': 'pro',
            'gender': 'male',
            'proRequired': true,
          },
        ],
        'proUnlocked': true,
        'defaultVoice': 'en-US-AvaMultilingualNeural',
        'canonicalLocale': 'en-US',
      });
      expect(catalog.proUnlocked, isTrue);
      expect(catalog.voices.length, 2);
      expect(catalog.voices.last.isPro, isTrue);
      expect(catalog.capabilities, CraftVoicesCapabilities.defaults);
    });

    test('CraftVoicesCatalog parses capabilities snake_case and camelCase', () {
      final catalog = CraftVoicesCatalog.fromJson({
        'voices': const <Object?>[],
        'capabilities': {
          'max_voice_duration_seconds': 600,
          'async_asr_threshold_seconds': 180,
          'max_sync_audio_bytes': 8388608,
          'asr_credits_per_minute': 720,
        },
      });
      expect(catalog.capabilities.maxVoiceDurationSeconds, 600);
      expect(catalog.capabilities.asyncAsrThresholdSeconds, 180);
      expect(catalog.capabilities.maxSyncAudioBytes, 8388608);
      expect(catalog.capabilities.asrCreditsPerMinute, 720);
    });

    test('parseCraftSseEvent parses long_text_handoff event', () {
      final event = parseCraftSseEvent(
        'long_text_handoff',
        jsonEncode({
          'source_text': 'Very long transcript text.',
          'detected_language': 'en',
          'input_mode': 'l2_polish',
          'duration_ms': 65000,
          'reason': 'exceeds_short_limit',
          'max_short_chars': 250,
          'credits_charged': 320,
        }),
      );
      expect(event, isA<CraftLongTextHandoffEvent>());
      final handoff = event! as CraftLongTextHandoffEvent;
      expect(handoff.sourceText, 'Very long transcript text.');
      expect(handoff.detectedLanguage, 'en');
      expect(handoff.inputMode, CraftInputMode.l2Polish);
      expect(handoff.durationMs, 65000);
      expect(handoff.creditsCharged, 320);
    });

    test('prepareDraft and runLongPassage serialize wire payloads', () async {
      final requests = <({String method, String path, String body})>[];
      final client = ApiClient(
        httpClient: MockClient((req) async {
          requests.add((
            method: req.method,
            path: req.url.path,
            body: req.body,
          ));
          if (req.url.path.endsWith('/craft/prepare')) {
            return http.Response(
              jsonEncode({
                'raw_text': 'um hello',
                'cleaned_text': 'Hello there.',
                'detected_language': 'en',
                'input_mode': 'l2_polish',
                'suggested_route': 'card',
                'estimated_credits': {
                  'card': 150,
                  'library_audio': 500,
                  'extract_cards': 400,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          final bodyMap = jsonDecode(req.body) as Map<String, dynamic>;
          if (bodyMap['mode'] == 'library_script') {
            return http.Response(
              jsonEncode({
                'mode': 'library_script',
                'title': 'Weekly Sync',
                'source_text': 'long text',
                'translated_text': 'Adapted script.',
                'target_language': 'en-US',
                'sentence_count': 4,
                'estimated_tts_credits': 300,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({
              'mode': 'extract_cards',
              'entries': [
                {
                  'id': 'ext-1',
                  'input_kind': 'text',
                  'input_mode': 'native_or_mixed',
                  'source_text': 's1',
                  'raw_source_text': 'um s1',
                  'context_note': 'Workplace',
                  're_rewrite_waiver_available': true,
                  'target_language': 'en-US',
                  'natural_text': 'Natural one.',
                  'concise_text': 'One.',
                  'formal_text': 'First point.',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        getBaseUrl: () async => 'https://enjoy.test',
        getAccessToken: () async => 'tok',
      );
      final api = CraftAiApi(client);

      final draft = await api.prepareDraft(
        text: 'um hello',
        targetLanguage: 'en-US',
        nativeLanguage: 'zh-CN',
        voice: 'ava',
      );
      expect(draft.rawText, 'um hello');
      expect(draft.cleanedText, 'Hello there.');
      expect(draft.suggestedRoute, CraftSuggestedRoute.card);
      expect(draft.estimatedCredits.card, 150);

      final script = await api.runLongPassage(
        text: 'long text',
        targetLanguage: 'en-US',
        mode: 'library_script',
        contextNote: 'Presentation',
        rawSourceText: 'um long text',
      );
      expect(script, isA<CraftLongLibraryScriptResult>());
      expect((script as CraftLongLibraryScriptResult).title, 'Weekly Sync');

      final extracted = await api.runLongPassage(
        text: 'long text',
        targetLanguage: 'en-US',
        mode: 'extract_cards',
        inputKind: 'voice',
      );
      expect(extracted, isA<CraftLongExtractCardsResult>());
      final entry = (extracted as CraftLongExtractCardsResult).entries.single;
      expect(entry.rawSourceText, 'um s1');
      expect(entry.contextNote, 'Workplace');
      expect(entry.reRewriteWaiverAvailable, isTrue);

      final prepareBody = jsonDecode(requests[0].body) as Map<String, dynamic>;
      expect(prepareBody['target_language'], 'en-US');
      final scriptBody = jsonDecode(requests[1].body) as Map<String, dynamic>;
      expect(scriptBody['context_note'], 'Presentation');
      expect(scriptBody['raw_source_text'], 'um long text');
    });
  });
}

final DateTime _epoch = DateTime.utc(2026, 1, 1);
