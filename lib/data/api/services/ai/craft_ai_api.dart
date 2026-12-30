/// Client for `/api/v1/ai/craft` SSE streaming and voice catalog.
library;

import 'dart:async';
import 'dart:convert';

import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/data/api/rest_api.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';

sealed class CraftStreamEvent {
  const CraftStreamEvent();
}

final class CraftEntryCreatedEvent extends CraftStreamEvent {
  const CraftEntryCreatedEvent({required this.id, required this.createdAt});

  final String id;
  final DateTime createdAt;
}

final class CraftSourceEvent extends CraftStreamEvent {
  const CraftSourceEvent({
    required this.sourceText,
    this.detectedLanguage,
    required this.inputMode,
  });

  final String sourceText;
  final String? detectedLanguage;
  final CraftInputMode inputMode;
}

final class CraftRewriteDoneEvent extends CraftStreamEvent {
  const CraftRewriteDoneEvent({
    required this.inputMode,
    required this.naturalText,
    required this.conciseText,
    required this.formalText,
    required this.highlights,
    this.tip,
  });

  final CraftInputMode inputMode;
  final String naturalText;
  final String conciseText;
  final String formalText;
  final List<CraftHighlight> highlights;
  final String? tip;
}

final class CraftAudioReadyEvent extends CraftStreamEvent {
  const CraftAudioReadyEvent({
    required this.variant,
    required this.voice,
    required this.speed,
    required this.audioUrl,
    this.durationMs,
    this.cached = false,
  });

  final CraftVariant variant;
  final String voice;
  final double speed;
  final String audioUrl;
  final int? durationMs;
  final bool cached;
}

final class CraftLongTextHandoffEvent extends CraftStreamEvent {
  const CraftLongTextHandoffEvent({
    required this.sourceText,
    this.detectedLanguage,
    required this.inputMode,
    this.durationMs,
    this.reason = 'exceeds_short_limit',
    this.maxShortChars = 250,
    this.creditsCharged = 0,
  });

  final String sourceText;
  final String? detectedLanguage;
  final CraftInputMode inputMode;
  final int? durationMs;
  final String reason;
  final int maxShortChars;
  final int creditsCharged;
}

final class CraftDoneEvent extends CraftStreamEvent {
  const CraftDoneEvent({required this.entry, required this.creditsCharged});

  final CraftEntryModel entry;
  final int creditsCharged;
}

final class CraftErrorEvent extends CraftStreamEvent {
  const CraftErrorEvent({
    required this.error,
    required this.message,
    this.statusCode,
  });

  final String error;
  final String message;
  final int? statusCode;
}

class CraftAiApi extends RestApi {
  CraftAiApi(super.client);

  static const _craftPath = '/api/v1/ai/craft';
  static const _preparePath = '/api/v1/ai/craft/prepare';
  static const _longPath = '/api/v1/ai/craft/long';
  static const _voicesPath = '/api/v1/ai/craft/voices';

  Future<CraftVoicesCatalog> fetchVoices({String? targetLanguage}) async {
    final json = await client.getJson(
      _voicesPath,
      queryParameters: {
        if (targetLanguage != null && targetLanguage.isNotEmpty)
          'language': targetLanguage,
      },
    );
    return CraftVoicesCatalog.fromJson(json);
  }

  Future<CraftPreparedDraft> prepareDraft({
    String? text,
    String? audioFilePath,
    List<int>? audioBytes,
    String audioFilename = 'voice.wav',
    required String targetLanguage,
    String? nativeLanguage,
    String? sourceLanguage,
    String? voice,
  }) async {
    final hasAudio =
        (audioFilePath != null && audioFilePath.isNotEmpty) ||
        audioBytes != null;
    final JsonMap json;
    if (hasAudio) {
      json = await client.postMultipartJson(
        _preparePath,
        fileFieldName: 'audio',
        filePath: audioFilePath,
        fileBytes: audioBytes,
        fileFilename: audioFilename,
        fields: {
          'target_language': targetLanguage,
          if (nativeLanguage != null && nativeLanguage.isNotEmpty)
            'native_language': nativeLanguage,
          if (sourceLanguage != null && sourceLanguage.isNotEmpty)
            'source_language': sourceLanguage,
          if (voice != null && voice.isNotEmpty) 'voice': voice,
        },
      );
    } else {
      json = await client.postJson(
        _preparePath,
        body: {
          'text': text ?? '',
          'targetLanguage': targetLanguage,
          if (nativeLanguage != null && nativeLanguage.isNotEmpty)
            'nativeLanguage': nativeLanguage,
          if (sourceLanguage != null && sourceLanguage.isNotEmpty)
            'sourceLanguage': sourceLanguage,
          if (voice != null && voice.isNotEmpty) 'voice': voice,
        },
      );
    }
    return CraftPreparedDraft.fromWireJson(json);
  }

  Future<CraftLongPassageResult> runLongPassage({
    required String text,
    required String targetLanguage,
    required String mode,
    String? nativeLanguage,
    String? sourceLanguage,
    String? contextNote,
    String? voice,
    String? inputKind,
    String? rawSourceText,
  }) async {
    final trimmedNote = contextNote?.trim();
    final trimmedRaw = rawSourceText?.trim();
    final json = await client.postJson(
      _longPath,
      body: {
        'text': text,
        'targetLanguage': targetLanguage,
        'mode': mode,
        if (nativeLanguage != null && nativeLanguage.isNotEmpty)
          'nativeLanguage': nativeLanguage,
        if (sourceLanguage != null && sourceLanguage.isNotEmpty)
          'sourceLanguage': sourceLanguage,
        if (trimmedNote != null && trimmedNote.isNotEmpty)
          'contextNote': trimmedNote,
        if (voice != null && voice.isNotEmpty) 'voice': voice,
        if (inputKind != null && inputKind.isNotEmpty) 'inputKind': inputKind,
        if (trimmedRaw != null && trimmedRaw.isNotEmpty)
          'rawSourceText': trimmedRaw,
      },
    );
    return CraftLongPassageResult.fromWireJson(
      json,
      fallbackMode: mode,
      fallbackSourceText: text,
      fallbackTargetLanguage: targetLanguage,
    );
  }

  Stream<CraftStreamEvent> streamCraftText({
    required String text,
    required String targetLanguage,
    String? nativeLanguage,
    String? voice,
    String? rawSourceText,
    String? contextNote,
    String? contextChunk,
    JsonMap? contextRef,
  }) {
    final trimmedRaw = rawSourceText?.trim();
    final trimmedNote = contextNote?.trim();
    return _streamRequest(
      body: {
        'text': text,
        'targetLanguage': targetLanguage,
        if (nativeLanguage != null && nativeLanguage.isNotEmpty)
          'nativeLanguage': nativeLanguage,
        if (voice != null && voice.isNotEmpty) 'voice': voice,
        if (trimmedRaw != null && trimmedRaw.isNotEmpty)
          'rawSourceText': trimmedRaw,
        if (trimmedNote != null && trimmedNote.isNotEmpty)
          'contextNote': trimmedNote,
        if (contextChunk != null && contextChunk.isNotEmpty)
          'contextChunk': contextChunk,
        if (contextRef != null && contextRef.isNotEmpty)
          'contextRef': contextRef,
      },
    );
  }

  Stream<CraftStreamEvent> streamCraftVoice({
    String? audioFilePath,
    List<int>? audioBytes,
    String audioFilename = 'voice.wav',
    required String targetLanguage,
    String? nativeLanguage,
    String? sourceLanguage,
    String? voice,
    String? rawSourceText,
    String? contextNote,
    String? contextChunk,
    JsonMap? contextRef,
  }) {
    final trimmedRaw = rawSourceText?.trim();
    final trimmedNote = contextNote?.trim();
    return _streamRequest(
      fileFieldName: 'audio',
      filePath: audioFilePath,
      fileBytes: audioBytes,
      fileFilename: audioFilename,
      fields: {
        'target_language': targetLanguage,
        if (nativeLanguage != null && nativeLanguage.isNotEmpty)
          'native_language': nativeLanguage,
        if (sourceLanguage != null && sourceLanguage.isNotEmpty)
          'source_language': sourceLanguage,
        if (voice != null && voice.isNotEmpty) 'voice': voice,
        if (trimmedRaw != null && trimmedRaw.isNotEmpty)
          'raw_source_text': trimmedRaw,
        if (trimmedNote != null && trimmedNote.isNotEmpty)
          'context_note': trimmedNote,
        if (contextChunk != null && contextChunk.isNotEmpty)
          'context_chunk': contextChunk,
        if (contextRef != null && contextRef.isNotEmpty)
          'context_ref': jsonEncode(contextRef),
      },
    );
  }

  Stream<CraftStreamEvent> _streamRequest({
    JsonMap? body,
    String? fileFieldName,
    String? filePath,
    List<int>? fileBytes,
    String? fileFilename,
    Map<String, String> fields = const {},
  }) async* {
    final streamed = await client.postSseStream(
      _craftPath,
      body: body,
      fileFieldName: fileFieldName,
      filePath: filePath,
      fileBytes: fileBytes,
      fileFilename: fileFilename,
      fields: fields,
    );
    yield* parseCraftSseByteStream(streamed.stream);
  }
}

Stream<CraftStreamEvent> parseCraftSseByteStream(
  Stream<List<int>> byteStream,
) async* {
  String? currentEvent;
  final dataLines = <String>[];

  Future<CraftStreamEvent?> flushFrame() async {
    if (dataLines.isEmpty) {
      currentEvent = null;
      return null;
    }
    final eventName = currentEvent ?? 'message';
    final rawData = dataLines.join('\n');
    currentEvent = null;
    dataLines.clear();
    return parseCraftSseEventGated(eventName, rawData);
  }

  await for (final line
      in byteStream
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())) {
    if (line.isEmpty) {
      final event = await flushFrame();
      if (event != null) yield event;
      continue;
    }
    if (line.startsWith(':')) continue;
    if (line.startsWith('event:')) {
      currentEvent = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      dataLines.add(line.substring(5).trimLeft());
    }
  }

  final trailing = await flushFrame();
  if (trailing != null) yield trailing;
}

/// Async counterpart of [parseCraftSseEvent] that decodes SSE payloads larger
/// than [kGatedJsonDecodeChars] off the UI isolate.
Future<CraftStreamEvent?> parseCraftSseEventGated(
  String eventName,
  String rawData,
) async {
  if (rawData.isEmpty) return null;
  JsonMap? decoded;
  try {
    decoded = castJsonObjectOrNull(await decodeJsonGated(rawData));
  } on FormatException {
    return null;
  }
  if (decoded == null) return null;
  return _craftStreamEventFromDecoded(eventName, decoded);
}

CraftStreamEvent? parseCraftSseEvent(String eventName, String rawData) {
  if (rawData.isEmpty) return null;
  JsonMap? decoded;
  try {
    decoded = castJsonObjectOrNull(jsonDecode(rawData));
  } on FormatException {
    return null;
  }
  if (decoded == null) return null;
  return _craftStreamEventFromDecoded(eventName, decoded);
}

CraftStreamEvent? _craftStreamEventFromDecoded(
  String eventName,
  JsonMap decoded,
) {
  switch (eventName) {
    case 'entry_created':
      final createdAtRaw = (decoded['created_at'] ?? decoded['createdAt'])
          ?.toString();
      return CraftEntryCreatedEvent(
        id: (decoded['id'] ?? '').toString(),
        createdAt:
            DateTime.tryParse(createdAtRaw ?? '') ?? DateTime.now().toUtc(),
      );
    case 'source':
      final modeRaw = (decoded['input_mode'] ?? decoded['inputMode'])
          ?.toString();
      return CraftSourceEvent(
        sourceText: (decoded['source_text'] ?? decoded['sourceText'] ?? '')
            .toString(),
        detectedLanguage:
            (decoded['detected_language'] ?? decoded['detectedLanguage'])
                ?.toString(),
        inputMode: modeRaw == 'l2_polish'
            ? CraftInputMode.l2Polish
            : CraftInputMode.nativeOrMixed,
      );
    case 'rewrite_done':
      final modeRaw = (decoded['input_mode'] ?? decoded['inputMode'])
          ?.toString();
      return CraftRewriteDoneEvent(
        inputMode: modeRaw == 'l2_polish'
            ? CraftInputMode.l2Polish
            : CraftInputMode.nativeOrMixed,
        naturalText: (decoded['natural_text'] ?? decoded['naturalText'] ?? '')
            .toString(),
        conciseText: (decoded['concise_text'] ?? decoded['conciseText'] ?? '')
            .toString(),
        formalText: (decoded['formal_text'] ?? decoded['formalText'] ?? '')
            .toString(),
        highlights: decodeCraftHighlightsDynamic(decoded['highlights']),
        tip: decoded['tip']?.toString(),
      );
    case 'audio_ready':
      final speedRaw = decoded['speed'];
      final durationRaw = decoded['duration_ms'] ?? decoded['durationMs'];
      return CraftAudioReadyEvent(
        variant: CraftVariantWire.parse(decoded['variant']?.toString()),
        voice: (decoded['voice'] ?? '').toString(),
        speed: speedRaw is num ? speedRaw.toDouble() : 1.0,
        audioUrl: (decoded['audio_url'] ?? decoded['audioUrl'] ?? '')
            .toString(),
        durationMs: durationRaw is num ? durationRaw.toInt() : null,
        cached: decoded['cached'] == true,
      );
    case 'long_text_handoff':
      final modeRaw = (decoded['input_mode'] ?? decoded['inputMode'])
          ?.toString();
      final durationRaw = decoded['duration_ms'] ?? decoded['durationMs'];
      final maxShortRaw =
          decoded['max_short_chars'] ?? decoded['maxShortChars'];
      final creditsRaw =
          decoded['credits_charged'] ?? decoded['creditsCharged'];
      return CraftLongTextHandoffEvent(
        sourceText: (decoded['source_text'] ?? decoded['sourceText'] ?? '')
            .toString(),
        detectedLanguage:
            (decoded['detected_language'] ?? decoded['detectedLanguage'])
                ?.toString(),
        inputMode: modeRaw == 'l2_polish'
            ? CraftInputMode.l2Polish
            : CraftInputMode.nativeOrMixed,
        durationMs: durationRaw is num ? durationRaw.toInt() : null,
        reason: (decoded['reason'] ?? 'exceeds_short_limit').toString(),
        maxShortChars: maxShortRaw is num ? maxShortRaw.toInt() : 250,
        creditsCharged: creditsRaw is num ? creditsRaw.toInt() : 0,
      );
    case 'done':
      final entryMap = castJsonObjectOrNull(decoded['entry']);
      if (entryMap == null) return null;
      final creditsRaw =
          decoded['credits_charged'] ?? decoded['creditsCharged'];
      return CraftDoneEvent(
        entry: CraftEntryModel.fromWireJson(entryMap),
        creditsCharged: creditsRaw is num ? creditsRaw.toInt() : 0,
      );
    case 'error':
      final statusRaw = decoded['status_code'] ?? decoded['statusCode'];
      return CraftErrorEvent(
        error: (decoded['error'] ?? 'craft_failed').toString(),
        message: (decoded['message'] ?? 'Craft failed').toString(),
        statusCode: statusRaw is num ? statusRaw.toInt() : null,
      );
    default:
      return null;
  }
}
