import 'package:enjoy_player/features/ai/data/azure_assessment_wav_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('normalizeWavForAzureAssessment', () {
    test('returns false when inputPath is empty', () async {
      final ok = await normalizeWavForAzureAssessment(
        inputPath: '',
        outputWavPath: '/tmp/out.wav',
      );
      expect(ok, isFalse);
    });

    test('returns false when inputPath is whitespace only', () async {
      final ok = await normalizeWavForAzureAssessment(
        inputPath: '   ',
        outputWavPath: '/tmp/out.wav',
      );
      expect(ok, isFalse);
    });

    test('returns false when input file does not exist', () async {
      final ok = await normalizeWavForAzureAssessment(
        inputPath:
            '/tmp/__definitely_missing_${DateTime.now().microsecondsSinceEpoch}.wav',
        outputWavPath: '/tmp/__definitely_missing_out.wav',
      );
      expect(ok, isFalse);
    });

    test('returns false when static input path does not exist', () async {
      expect(
        await normalizeWavForAzureAssessment(
          inputPath: '/nonexistent/azure_input.wav',
          outputWavPath: '/tmp/azure_out.wav',
        ),
        isFalse,
      );
    });
  });

  group('tryCreateNormalizedAzureAssessmentWav', () {
    test('returns null when normalize fails', () async {
      final out = await tryCreateNormalizedAzureAssessmentWav(
        '/tmp/__missing_input_${DateTime.now().microsecondsSinceEpoch}.wav',
      );
      expect(out, isNull);
    });

    test('returns null when input path is empty', () async {
      final out = await tryCreateNormalizedAzureAssessmentWav('');
      expect(out, isNull);
    });

    test('returns null when normalization fails', () async {
      final result = await tryCreateNormalizedAzureAssessmentWav(
        '/nonexistent/recording.wav',
      );
      expect(result, isNull);
    });
  });
}
