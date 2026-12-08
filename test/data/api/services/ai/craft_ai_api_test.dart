import 'dart:async';
import 'dart:convert';

import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:flutter_test/flutter_test.dart';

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
    });
  });
}

final DateTime _epoch = DateTime.utc(2026, 1, 1);
