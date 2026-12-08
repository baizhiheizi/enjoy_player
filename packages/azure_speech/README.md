# azure_speech

Flutter plugin wrapping the **Microsoft Azure Cognitive Services Speech SDK** on Android, iOS, macOS, Windows, and Linux.

The Dart API starts with **pronunciation assessment** (one-shot WAV file, authorization-token auth); additional Speech scenarios can be added over time without renaming the package.

## Supported platforms

| Platform | Native SDK |
|----------|------------|
| Android | `com.microsoft.cognitiveservices.speech:client-sdk` (Maven) |
| iOS | `MicrosoftCognitiveServicesSpeech-iOS` (CocoaPods) |
| macOS | `MicrosoftCognitiveServicesSpeech-macOS` (CocoaPods) |
| Windows | `Microsoft.CognitiveServices.Speech` (NuGet, fetched at CMake configure) |
| Linux | `Microsoft.CognitiveServices.Speech` (same NuGet, `runtimes/linux-x64` or `linux-arm64`, fetched at CMake configure) |

**Web** is not supported (`UnsupportedError`).

## Usage

```dart
import 'package:azure_speech/azure_speech.dart';

final outcome = await AzureSpeech.instance.assess(
  AzurePronunciationAssessmentParams(
    audioPath: '/path/to/file.wav',
    referenceText: 'Hello world',
    language: 'en-US',
    token: azureAuthorizationToken,
    region: 'eastus',
  ),
);

final scores = outcome.detail.primaryScores;
```

Audio should be **16 kHz, 16-bit, mono WAV** (same convention as the web `azure-assessment-core` flow).

## Linux

The Linux plugin (`linux/`) uses the Speech SDK's C++ API with the same pinned
NuGet package as Windows. CMake copies `libMicrosoft.CognitiveServices.Speech.core.so`
and the OpenSSL platform shims (`libpal_azure_c_shared*.so`) next to the plugin
and exports them as bundled libraries, so the app bundle loads them from
`lib/` via `$ORIGIN`. Runtime requirement: the host's OpenSSL (3.x or 1.1).
See [ADR-0096](../../docs/decisions/0096-native-azure-speech-sdk-on-linux.md).

## Synthesis & word boundaries

`AzureSpeech.instance.synthesize` crosses the `azure_speech` method channel and returns a **String** in one of two shapes:

- **Shape A** — JSON object when word boundaries are available: `{"audio": "<base64 WAV>", "wordBoundaries": [{"text": "Hello", "audioOffset": 50000, "duration": 320000}, …]}`. Punctuation boundaries carry the punctuation character(s) as `text`; punctuation classification is done Dart-side by text content (the native `boundaryType` is deliberately not emitted — the ObjC enum has a `Word`/`Punctuation` collision).
- **Shape B** — plain base64 string (legacy / no boundaries; BYOK OpenAI HTTP and Linux). The Dart side detects it via `!raw.startsWith('{')`; boundaries come back empty, which downstream consumers treat as the blank-transcript fallback.

`audioOffset` and `duration` are **100-nanosecond ticks** on the wire. The native SDK units differ per platform, and each handler must normalize before emitting — `audioOffset` is ticks everywhere, but **`duration` is milliseconds on Windows (`× 10000`) and seconds on iOS/macOS (`× 10_000_000`)**; Android emits ticks verbatim. Unit mistakes here silently corrupt cue timing. The Dart decoder divides both by 10000 to milliseconds.

## Errors

Failures surface as [`AzureSpeechException`](lib/src/azure_speech_exception.dart) or `PlatformException` with codes such as `no_speech` and `azure_speech_error`.

## Layout

The package is a Flutter **plugin** (`flutter.plugin.platforms` in `pubspec.yaml`) under `packages/` so it can be moved to a standalone repo with minimal changes.
