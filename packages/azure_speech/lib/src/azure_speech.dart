import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:azure_speech/src/azure_speech_assessment_outcome.dart';
import 'package:azure_speech/src/azure_speech_exception.dart';
import 'package:azure_speech/src/azure_speech_params.dart';
import 'package:azure_speech/src/azure_speech_synthesis_outcome.dart';
import 'package:azure_speech/src/azure_speech_synthesis_params.dart';
import 'package:azure_speech/src/azure_speech_transcription_outcome.dart';
import 'package:azure_speech/src/azure_speech_transcription_params.dart';
import 'package:azure_speech/src/models.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

const int kAzureIsolateDecodeThreshold = 16 * 1024;

int _debugAzureIsolateParseCount = 0;

@visibleForTesting
int get debugAzureIsolateParseCount => _debugAzureIsolateParseCount;

@visibleForTesting
void debugResetAzureIsolateParseCount() {
  _debugAzureIsolateParseCount = 0;
}

AzureSpeechAssessmentOutcome _parseAssessmentPayload(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map) {
    throw AzureSpeechException(
      code: 'parse_error',
      message: 'Assessment JSON root was not an object.',
      details: raw,
    );
  }
  final root = decoded is Map<String, dynamic>
      ? decoded
      : Map<String, dynamic>.from(decoded);
  final detail = AzurePronunciationAssessmentResult.fromJson(root);
  return AzureSpeechAssessmentOutcome(detail: detail, rawJson: root);
}

AzureSpeechSynthesisOutcome _parseSynthesisPayload(String raw) {
  if (raw.startsWith('{')) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final audioB64 = decoded['audio'] as String? ?? '';
    if (audioB64.isEmpty) {
      throw const AzureSpeechException(
        code: 'empty_result',
        message: 'Native layer returned no synthesis audio.',
      );
    }
    final bytes = base64Decode(audioB64);
    final wbList = decoded['wordBoundaries'] as List? ?? [];
    final wordBoundaries = wbList.map((w) {
      final m = w as Map<String, dynamic>;
      final audioOffsetTicks = (m['audioOffset'] as num?)?.toInt() ?? 0;
      final durationTicks = (m['duration'] as num?)?.toInt() ?? 0;
      return AzureWordBoundary(
        text: m['text'] as String? ?? '',
        audioOffsetMs: (audioOffsetTicks / 10000).round(),
        durationMs: (durationTicks / 10000).round(),
      );
    }).toList();
    return AzureSpeechSynthesisOutcome(
      audioBytes: bytes,
      wordBoundaries: wordBoundaries,
    );
  }

  final bytes = base64Decode(raw);
  return AzureSpeechSynthesisOutcome(audioBytes: bytes);
}

AzureSpeechSynthesisOutcome _parseBinarySynthesisMap(
  Map<Object?, Object?> decoded,
) {
  final rawAudio = decoded['audio'];
  final Uint8List bytes;
  if (rawAudio is Uint8List) {
    bytes = rawAudio;
  } else if (rawAudio is List<int>) {
    bytes = Uint8List.fromList(rawAudio);
  } else {
    throw const AzureSpeechException(
      code: 'parse_error',
      message: 'Native synthesis audio field was not binary bytes.',
    );
  }
  if (bytes.isEmpty) {
    throw const AzureSpeechException(
      code: 'empty_result',
      message: 'Native layer returned no synthesis audio.',
    );
  }
  final wbRaw = decoded['wordBoundaries'];
  final wordBoundaries = <AzureWordBoundary>[];
  if (wbRaw is List<Object?>) {
    for (final entry in wbRaw) {
      if (entry is! Map<Object?, Object?>) continue;
      final audioOffsetTicks = (entry['audioOffset'] as num?)?.toInt() ?? 0;
      final durationTicks = (entry['duration'] as num?)?.toInt() ?? 0;
      wordBoundaries.add(
        AzureWordBoundary(
          text: entry['text'] as String? ?? '',
          audioOffsetMs: (audioOffsetTicks / 10000).round(),
          durationMs: (durationTicks / 10000).round(),
        ),
      );
    }
  }
  return AzureSpeechSynthesisOutcome(
    audioBytes: bytes,
    wordBoundaries: wordBoundaries,
  );
}

/// Entry point for Azure Speech operations from Dart.
///
/// Single implementation holding the platform [MethodChannel] — the former
/// `AzureSpeechPlatform` interface + facade double layer collapsed into this
/// class (one implementation existed; the interface was never reassigned).
/// Every platform, Linux included, runs the native Speech SDK.
final class AzureSpeech {
  AzureSpeech({MethodChannel? channel, this._timeout = kDefaultTimeout})
    : _channel = channel ?? const MethodChannel('azure_speech');

  /// Default wall-clock timeout for native Azure Speech calls.
  static const Duration kDefaultTimeout = Duration(seconds: 60);

  static final AzureSpeech instance = AzureSpeech();

  final MethodChannel _channel;
  final Duration _timeout;

  /// One-shot pronunciation assessment from a WAV file (token or subscription key).
  Future<AzureSpeechAssessmentOutcome> assess(
    AzurePronunciationAssessmentParams params, {
    Duration? timeout,
  }) => _guard(() async {
    final raw = await _channel
        .invokeMethod<String>('assess', params.toMap())
        .timeout(timeout ?? _timeout);
    if (raw == null || raw.isEmpty) {
      throw const AzureSpeechException(
        code: 'empty_result',
        message: 'Native layer returned no JSON.',
      );
    }
    if (raw.length > kAzureIsolateDecodeThreshold) {
      _debugAzureIsolateParseCount++;
      return Isolate.run(() => _parseAssessmentPayload(raw));
    }
    return _parseAssessmentPayload(raw);
  });

  /// One-shot speech recognition from a WAV file (subscription key).
  Future<AzureSpeechTranscriptionOutcome> transcribe(
    AzureSpeechTranscriptionParams params, {
    Duration? timeout,
  }) => _guard(() async {
    final raw = await _channel
        .invokeMethod<String>('transcribe', params.toMap())
        .timeout(timeout ?? _timeout);
    if (raw == null) {
      throw const AzureSpeechException(
        code: 'empty_result',
        message: 'Native layer returned no transcription text.',
      );
    }
    return AzureSpeechTranscriptionOutcome(text: raw);
  });

  /// Text-to-speech synthesis (subscription key or token); returns WAV bytes.
  ///
  /// Accepts the preferred binary map (`{'audio': Uint8List, 'wordBoundaries': ...}`),
  /// raw `Uint8List`, or legacy Base64/JSON strings for compatibility.
  Future<AzureSpeechSynthesisOutcome> synthesize(
    AzureSpeechSynthesisParams params, {
    Duration? timeout,
  }) => _guard(() async {
    final raw = await _channel
        .invokeMethod<Object?>('synthesize', params.toMap())
        .timeout(timeout ?? _timeout);
    if (raw == null) {
      throw const AzureSpeechException(
        code: 'empty_result',
        message: 'Native layer returned no synthesis audio.',
      );
    }
    if (raw is Uint8List) {
      if (raw.isEmpty) {
        throw const AzureSpeechException(
          code: 'empty_result',
          message: 'Native layer returned no synthesis audio.',
        );
      }
      return AzureSpeechSynthesisOutcome(audioBytes: raw);
    }
    if (raw is Map<Object?, Object?>) {
      return _parseBinarySynthesisMap(raw);
    }
    if (raw is String) {
      if (raw.isEmpty) {
        throw const AzureSpeechException(
          code: 'empty_result',
          message: 'Native layer returned no synthesis audio.',
        );
      }
      if (raw.length > kAzureIsolateDecodeThreshold) {
        _debugAzureIsolateParseCount++;
        return Isolate.run(() => _parseSynthesisPayload(raw));
      }
      return _parseSynthesisPayload(raw);
    }
    throw AzureSpeechException(
      code: 'parse_error',
      message: 'Unexpected synthesis payload type: ${raw.runtimeType}.',
    );
  });

  /// Maps platform errors onto [AzureSpeechException] with the original
  /// stack trace preserved.
  static Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on TimeoutException catch (e, st) {
      Error.throwWithStackTrace(
        AzureSpeechException(
          code: 'timeout',
          message: e.message ?? 'Azure Speech request timed out.',
        ),
        st,
      );
    } on PlatformException catch (e, st) {
      Error.throwWithStackTrace(
        AzureSpeechException(
          code: e.code,
          message: e.message ?? e.code,
          details: e.details,
        ),
        st,
      );
    } on FormatException catch (e, st) {
      Error.throwWithStackTrace(
        AzureSpeechException(code: 'parse_error', message: e.message),
        st,
      );
    }
  }
}
