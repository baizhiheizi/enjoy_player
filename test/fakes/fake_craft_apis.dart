import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/domain/craft/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';

import '../fixtures/test_api_client.dart';

/// Offline [CraftAiApi] emitting a default rewrite + audio stream.
class FakeCraftAiApi extends CraftAiApi {
  FakeCraftAiApi({String? accessToken})
    : super(
        createTestApiClient(accessToken: accessToken ?? 'test-craft-session'),
      );

  @override
  Future<CraftVoicesCatalog> fetchVoices({String? targetLanguage}) async =>
      const CraftVoicesCatalog(
        voices: kFallbackCraftVoices,
        proUnlocked: false,
        defaultVoice: 'en-US-AvaMultilingualNeural',
        canonicalLocale: 'en-US',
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
    Map<String, dynamic>? contextRef,
  }) async* {
    final now = DateTime.utc(2026, 12, 7, 9);
    yield CraftEntryCreatedEvent(id: 'entry-1', createdAt: now);
    yield CraftSourceEvent(
      sourceText: text,
      detectedLanguage: 'zh',
      inputMode: CraftInputMode.nativeOrMixed,
    );
    yield const CraftRewriteDoneEvent(
      inputMode: CraftInputMode.nativeOrMixed,
      naturalText: 'The timeline is too tight.',
      conciseText: 'Too tight.',
      formalText: 'Our timeline is quite constrained.',
      highlights: [CraftHighlight(phrase: 'too tight', note: '时间太紧')],
      tip: 'Use tight for deadlines.',
    );
    yield const CraftAudioReadyEvent(
      variant: CraftVariant.natural,
      voice: 'en-US-AvaMultilingualNeural',
      speed: 1.0,
      audioUrl: 'https://enjoy.test/audio/natural.mp3',
      durationMs: 1100,
    );
    yield CraftDoneEvent(
      entry: CraftEntryModel(
        id: 'entry-1',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: text,
        targetLanguage: targetLanguage,
        naturalText: 'The timeline is too tight.',
        conciseText: 'Too tight.',
        formalText: 'Our timeline is quite constrained.',
        highlights: const [CraftHighlight(phrase: 'too tight', note: '时间太紧')],
        tip: 'Use tight for deadlines.',
        voice: 'en-US-AvaMultilingualNeural',
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/natural.mp3',
            durationMs: 1100,
          ),
        },
        createdAt: now,
        updatedAt: now,
      ),
      creditsCharged: 168,
    );
  }
}

/// Scriptable [CraftAiApi] yielding caller-supplied events with optional drop.
class ScriptedCraftAiApi extends CraftAiApi {
  ScriptedCraftAiApi({this.events = const [], this.throwAfterEvents = false})
    : super(createTestApiClient(accessToken: 'test-craft-session'));

  final List<CraftStreamEvent> events;
  final bool throwAfterEvents;

  @override
  Future<CraftVoicesCatalog> fetchVoices({String? targetLanguage}) async =>
      const CraftVoicesCatalog(
        voices: kFallbackCraftVoices,
        proUnlocked: false,
        defaultVoice: 'en-US-AvaMultilingualNeural',
        canonicalLocale: 'en-US',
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
    Map<String, dynamic>? contextRef,
  }) async* {
    for (final event in events) {
      yield event;
    }
    if (throwAfterEvents) {
      throw const SocketException('transport dropped mid-stream');
    }
  }
}

/// Offline [CraftEntriesApi] recording list/update/delete calls and returning
/// canned synthesize payloads.
class FakeCraftEntriesApi extends CraftEntriesApi {
  FakeCraftEntriesApi({
    this.serverList = const [],
    ApiClient? client,
    this.onUpdate,
    this.updateResponse,
  }) : super(client ?? createTestApiClient(accessToken: 'test-craft-session'));

  List<Map<String, dynamic>> serverList;
  final Future<void> Function()? onUpdate;
  final Map<String, dynamic>? updateResponse;
  final Completer<void> started = Completer<void>();
  Completer<void>? pause;
  int calls = 0;
  int synthesizeCalls = 0;
  String? lastUpdatedAfter;
  bool? lastIncludeDeleted;
  String? patchedId;
  Map<String, dynamic>? patchedBody;
  String? deletedId;

  @override
  Future<List<Map<String, dynamic>>> list({
    int? limit,
    String? updatedAfter,
    bool includeDeleted = true,
  }) async {
    if (++calls == 1 && !started.isCompleted) started.complete();
    await pause?.future;
    lastUpdatedAfter = updatedAfter;
    lastIncludeDeleted = includeDeleted;
    return serverList;
  }

  @override
  Future<Map<String, dynamic>> update(
    String id,
    Map<String, dynamic> craftEntry,
  ) async {
    patchedId = id;
    patchedBody = craftEntry;
    if (onUpdate != null) await onUpdate!();
    return updateResponse ??
        {'id': id, 'updatedAt': '2026-12-07T10:00:00.000000Z'};
  }

  @override
  Future<Map<String, dynamic>> delete(String id) async {
    deletedId = id;
    return {'id': id};
  }

  @override
  Future<Map<String, dynamic>> synthesize(
    String id, {
    required String variant,
    String? voice,
    double speed = 1.0,
  }) async {
    synthesizeCalls++;
    return {
      'variant': variant,
      'audioUrl': 'https://enjoy.test/audio/$variant.mp3',
      'durationMs': 800,
    };
  }
}
