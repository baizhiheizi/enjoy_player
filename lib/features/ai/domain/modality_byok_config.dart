import 'package:meta/meta.dart';

import 'package:enjoy_player/features/ai/domain/llm_api_spec.dart';
import 'package:enjoy_player/features/ai/domain/speech_byok_kind.dart';

@immutable
final class LlmByokConfig {
  const LlmByokConfig({
    required this.apiSpec,
    required this.baseUrl,
    required this.model,
    this.presetId,
  });

  final LlmApiSpec apiSpec;
  final String baseUrl;
  final String model;
  final String? presetId;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LlmByokConfig &&
            other.apiSpec == apiSpec &&
            other.baseUrl == baseUrl &&
            other.model == model &&
            other.presetId == presetId);
  }

  @override
  int get hashCode => Object.hash(apiSpec, baseUrl, model, presetId);

  @override
  String toString() {
    return 'LlmByokConfig(apiSpec: $apiSpec, baseUrl: $baseUrl, '
        'model: $model, presetId: $presetId)';
  }
}

@immutable
final class SpeechByokConfig {
  const SpeechByokConfig({
    required this.kind,
    this.baseUrl,
    this.model,
    this.region,
    this.presetId,
  });

  final SpeechByokKind kind;
  final String? baseUrl;
  final String? model;
  final String? region;
  final String? presetId;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SpeechByokConfig &&
            other.kind == kind &&
            other.baseUrl == baseUrl &&
            other.model == model &&
            other.region == region &&
            other.presetId == presetId);
  }

  @override
  int get hashCode => Object.hash(kind, baseUrl, model, region, presetId);

  @override
  String toString() {
    return 'SpeechByokConfig(kind: $kind, baseUrl: $baseUrl, '
        'model: $model, region: $region, presetId: $presetId)';
  }
}
