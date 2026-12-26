/// On-device forced alignment (PCM in, Echogarden-shaped timings out).
library;

export 'src/alignment_service.dart' show align, alignSegments;
export 'src/constants.dart';
export 'src/failures.dart';
export 'src/language_map.dart'
    show
        isSupportedAlignmentLanguage,
        kEspeakRequiredDataRelativePaths,
        kEspeakVoiceByLanguageTag,
        kSupportedAlignmentLanguageTags;
export 'src/outcome.dart';
export 'src/phonemize.dart';
export 'src/request.dart';
export 'src/synth/espeak_ffi.dart'
    show
        debugSetEspeakFfiAvailable,
        decodeEspeakPhonemeIdBytes,
        espeakFfiIsAvailable;
export 'src/synth/espeak_ng_synthesizer.dart' show EspeakNgSynthesizer;
export 'src/synth/native_paths.dart'
    show
        kEspeakAndroidSoname,
        missingEspeakRequiredDataFiles,
        resolveEspeakDataPath,
        resolveEspeakLibraryPath,
        setEspeakNativePathOverrides;
export 'src/synth/resample.dart';
export 'src/synth/spoken_reference.dart';
export 'src/types.dart';
