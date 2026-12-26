import 'package:meta/meta.dart';

@immutable
final class TranslationResult {
  factory TranslationResult.fromJson(Map<String, dynamic> json) =>
      TranslationResult(
        translatedText: json['translatedText'] as String,
        sourceLanguage: json['sourceLanguage'] as String?,
        targetLanguage: json['targetLanguage'] as String,
      );

  const TranslationResult({
    required this.translatedText,
    this.sourceLanguage,
    required this.targetLanguage,
  });

  final String translatedText;
  final String? sourceLanguage;
  final String targetLanguage;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'translatedText': translatedText,
    'sourceLanguage': sourceLanguage,
    'targetLanguage': targetLanguage,
  };

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TranslationResult &&
            other.translatedText == translatedText &&
            other.sourceLanguage == sourceLanguage &&
            other.targetLanguage == targetLanguage);
  }

  @override
  int get hashCode =>
      Object.hash(translatedText, sourceLanguage, targetLanguage);

  @override
  String toString() {
    return 'TranslationResult(translatedText: $translatedText, '
        'sourceLanguage: $sourceLanguage, targetLanguage: $targetLanguage)';
  }
}
