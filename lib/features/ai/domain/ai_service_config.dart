import 'package:meta/meta.dart';

import 'package:enjoy_player/features/ai/domain/ai_provider.dart';
import 'package:enjoy_player/features/ai/domain/modality_byok_config.dart';

@immutable
final class AIServiceConfig {
  const AIServiceConfig({
    required this.provider,
    this.llmByok,
    this.speechByok,
  });

  final AIProvider provider;
  final LlmByokConfig? llmByok;
  final SpeechByokConfig? speechByok;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AIServiceConfig &&
            other.provider == provider &&
            other.llmByok == llmByok &&
            other.speechByok == speechByok);
  }

  @override
  int get hashCode => Object.hash(provider, llmByok, speechByok);

  @override
  String toString() {
    return 'AIServiceConfig(provider: $provider, llmByok: $llmByok, '
        'speechByok: $speechByok)';
  }
}
