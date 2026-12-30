import Cocoa
import FlutterMacOS
import MicrosoftCognitiveServicesSpeech

public class AzureSpeechPlugin: NSObject, FlutterPlugin {
  private static let operationTimeoutSeconds: TimeInterval = 55.0
  private static let maxConcurrentCalls = 4

  private final class CallState {
    private let lock = NSLock()
    private var replied = false
    private var released = false
    var timeoutItem: DispatchWorkItem?
    private let onRelease: () -> Void
    private let deliver: (Any) -> Void

    init(onRelease: @escaping () -> Void, deliver: @escaping (Any) -> Void) {
      self.onRelease = onRelease
      self.deliver = deliver
    }

    func finish(_ payload: Any) {
      lock.lock()
      guard !replied else {
        lock.unlock()
        return
      }
      replied = true
      let item = timeoutItem
      timeoutItem = nil
      lock.unlock()
      item?.cancel()
      deliver(payload)
    }

    func releaseSlot() {
      lock.lock()
      guard !released else {
        lock.unlock()
        return
      }
      released = true
      lock.unlock()
      onRelease()
    }
  }

  private let sdkQueue = DispatchQueue(
    label: "dev.enjoy_player.azure_speech",
    qos: .userInitiated,
    attributes: .concurrent)
  private let stateLock = NSLock()
  private var activeSdkCalls = 0
  private var isDisposed = false

  deinit {
    stateLock.lock()
    isDisposed = true
    stateLock.unlock()
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = AzureSpeechPlugin()
    let channel = FlutterMethodChannel(
      name: "azure_speech",
      binaryMessenger: registrar.messenger)
    channel.setMethodCallHandler { call, result in
      plugin.handle(call, result: result)
    }
  }

  private func checkDisposed() -> Bool {
    stateLock.lock()
    defer { stateLock.unlock() }
    return isDisposed
  }

  private func tryAcquireSlot() -> FlutterError? {
    stateLock.lock()
    defer { stateLock.unlock() }
    if isDisposed {
      return FlutterError(
        code: "cancelled", message: "Azure Speech plugin disposed", details: nil)
    }
    // Track live SDK executions instead of waiter lifetime so timed-out calls
    // continue occupying a slot until the underlying SDK call actually finishes.
    if activeSdkCalls >= Self.maxConcurrentCalls {
      return FlutterError(
        code: "busy", message: "Azure Speech concurrency limit reached", details: nil)
    }
    activeSdkCalls += 1
    return nil
  }

  private func releaseSlot() {
    stateLock.lock()
    if activeSdkCalls > 0 { activeSdkCalls -= 1 }
    stateLock.unlock()
  }

  private static func flutterError(from error: Error) -> FlutterError {
    let nsError = error as NSError
    if nsError.domain == "AzureSpeechTimeout" {
      return FlutterError(code: "timeout", message: nsError.localizedDescription, details: nil)
    }
    if nsError.domain == "AzureSpeechBadArgs" {
      return FlutterError(code: "bad_args", message: nsError.localizedDescription, details: nil)
    }
    if nsError.domain == "AzureSpeech" {
      let code = nsError.code == 1 ? "no_speech" : "azure_speech_error"
      return FlutterError(code: code, message: nsError.localizedDescription, details: nil)
    }
    return FlutterError(
      code: "azure_speech_error", message: error.localizedDescription, details: nil)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let args = call.arguments as? [String: Any] else {
      result(FlutterError(code: "bad_args", message: "Expected map", details: nil))
      return
    }
    guard call.method == "assess" || call.method == "transcribe" || call.method == "synthesize" else {
      result(FlutterMethodNotImplemented)
      return
    }
    if let error = tryAcquireSlot() {
      result(error)
      return
    }

    let callState = CallState(
      onRelease: { [weak self] in
        self?.releaseSlot()
      },
      deliver: { [weak self] payload in
        DispatchQueue.main.async {
          guard let self = self, !self.checkDisposed() else { return }
          result(payload)
        }
      })

    let timeoutItem = DispatchWorkItem {
      callState.finish(
        FlutterError(
          code: "timeout",
          message: "Azure Speech \(call.method) timed out",
          details: nil))
    }
    callState.timeoutItem = timeoutItem
    DispatchQueue.global(qos: .userInitiated).asyncAfter(
      deadline: .now() + Self.operationTimeoutSeconds,
      execute: timeoutItem)

    sdkQueue.async { [weak self] in
      guard let self = self, !self.checkDisposed() else {
        callState.finish(
          FlutterError(
            code: "cancelled", message: "Azure Speech plugin disposed", details: nil))
        callState.releaseSlot()
        return
      }
      do {
        switch call.method {
        case "assess":
          try Self.startAssessment(args: args, callState: callState)
        case "transcribe":
          try Self.startTranscription(args: args, callState: callState)
        default:
          try Self.startSynthesis(args: args, callState: callState)
        }
      } catch {
        callState.finish(Self.flutterError(from: error))
        callState.releaseSlot()
      }
    }
  }

  private static func requiredString(_ args: [String: Any], _ key: String) throws -> String {
    guard let value = args[key] as? String, !value.isEmpty else {
      throw NSError(
        domain: "AzureSpeechBadArgs", code: 0,
        userInfo: [NSLocalizedDescriptionKey: "Missing or invalid '\(key)'"])
    }
    return value
  }

  private static func startAssessment(args: [String: Any], callState: CallState) throws {
    let audioPath = try requiredString(args, "audioPath")
    let referenceText = try requiredString(args, "referenceText")
    let language = try requiredString(args, "language")
    let token = args["token"] as? String
    let subscriptionKey = args["subscriptionKey"] as? String
    let region = try requiredString(args, "region")
    let enableProsody = (args["enableProsody"] as? Bool) ?? true
    let enableMiscue = (args["enableMiscue"] as? Bool) ?? true
    let nbestPhonemeCount = (args["nbestPhonemeCount"] as? Int) ?? 1
    let phonemeAlphabet = (args["phonemeAlphabet"] as? String) ?? "IPA"
    let granularityStr = (args["granularity"] as? String) ?? "Phoneme"

    let granularity: SPXPronunciationAssessmentGranularity
    switch granularityStr {
    case "Word": granularity = .word
    case "FullText": granularity = .fullText
    default: granularity = .phoneme
    }

    let speechConfig: SPXSpeechConfiguration
    if let key = subscriptionKey, !key.isEmpty {
      speechConfig = try SPXSpeechConfiguration(subscription: key, region: region)
    } else if let authToken = token, !authToken.isEmpty {
      speechConfig = try SPXSpeechConfiguration(authorizationToken: authToken, region: region)
    } else {
      throw NSError(
        domain: "AzureSpeechBadArgs", code: 0,
        userInfo: [NSLocalizedDescriptionKey: "Either subscriptionKey or token is required"])
    }
    speechConfig.speechRecognitionLanguage = language

    guard let audioConfig = SPXAudioConfiguration(wavFileInput: audioPath) else {
      throw NSError(
        domain: "AzureSpeech", code: 4,
        userInfo: [NSLocalizedDescriptionKey: "Could not open audio file"])
    }

    let pronunciationConfig = try SPXPronunciationAssessmentConfiguration(
      referenceText,
      gradingSystem: .hundredMark,
      granularity: granularity,
      enableMiscue: enableMiscue)
    if enableProsody {
      pronunciationConfig.enableProsodyAssessment()
    }
    pronunciationConfig.phonemeAlphabet = phonemeAlphabet
    pronunciationConfig.nbestPhonemeCount = nbestPhonemeCount

    let speechRecognizer = try SPXSpeechRecognizer(
      speechConfiguration: speechConfig, audioConfiguration: audioConfig)
    try pronunciationConfig.apply(to: speechRecognizer)

    try speechRecognizer.recognizeOnceAsync { recognitionResult in
      _ = speechRecognizer
      defer { callState.releaseSlot() }
      if recognitionResult.reason == SPXResultReason.recognizedSpeech {
        let json = recognitionResult.properties?.getPropertyBy(
          SPXPropertyId.speechServiceResponseJsonResult)
        if let json = json, !json.isEmpty {
          callState.finish(json)
        } else {
          callState.finish(
            FlutterError(code: "azure_speech_error", message: "Empty JsonResult", details: nil))
        }
      } else if recognitionResult.reason == SPXResultReason.noMatch {
        callState.finish(
          FlutterError(code: "no_speech", message: "No speech detected", details: nil))
      } else if recognitionResult.reason == SPXResultReason.canceled {
        let cancellationDetails = try? SPXCancellationDetails(
          fromCanceledRecognitionResult: recognitionResult)
        let msg = "\(String(describing: cancellationDetails?.reason)): \(cancellationDetails?.errorDetails ?? "")"
        callState.finish(
          FlutterError(code: "azure_speech_error", message: msg, details: nil))
      } else {
        callState.finish(
          FlutterError(
            code: "azure_speech_error", message: "Unexpected result reason", details: nil))
      }
    }
  }

  private static func startTranscription(args: [String: Any], callState: CallState) throws {
    let audioPath = try requiredString(args, "audioPath")
    let language = try requiredString(args, "language")
    let subscriptionKey = try requiredString(args, "subscriptionKey")
    let region = try requiredString(args, "region")

    let speechConfig = try SPXSpeechConfiguration(subscription: subscriptionKey, region: region)
    speechConfig.speechRecognitionLanguage = language

    guard let audioConfig = SPXAudioConfiguration(wavFileInput: audioPath) else {
      throw NSError(
        domain: "AzureSpeech", code: 4,
        userInfo: [NSLocalizedDescriptionKey: "Could not open audio file"])
    }

    let speechRecognizer = try SPXSpeechRecognizer(
      speechConfiguration: speechConfig, audioConfiguration: audioConfig)

    try speechRecognizer.recognizeOnceAsync { recognitionResult in
      _ = speechRecognizer
      defer { callState.releaseSlot() }
      if recognitionResult.reason == SPXResultReason.recognizedSpeech {
        let text = recognitionResult.text ?? ""
        if text.isEmpty {
          callState.finish(
            FlutterError(
              code: "azure_speech_error", message: "Empty transcription text", details: nil))
        } else {
          callState.finish(text)
        }
      } else if recognitionResult.reason == SPXResultReason.noMatch {
        callState.finish(
          FlutterError(code: "no_speech", message: "No speech detected", details: nil))
      } else if recognitionResult.reason == SPXResultReason.canceled {
        let cancellationDetails = try? SPXCancellationDetails(
          fromCanceledRecognitionResult: recognitionResult)
        let msg = "\(String(describing: cancellationDetails?.reason)): \(cancellationDetails?.errorDetails ?? "")"
        callState.finish(
          FlutterError(code: "azure_speech_error", message: msg, details: nil))
      } else {
        callState.finish(
          FlutterError(
            code: "azure_speech_error", message: "Unexpected result reason", details: nil))
      }
    }
  }

  private static func startSynthesis(args: [String: Any], callState: CallState) throws {
    let text = try requiredString(args, "text")
    let language = try requiredString(args, "language")
    let token = args["token"] as? String
    let subscriptionKey = args["subscriptionKey"] as? String
    let region = try requiredString(args, "region")
    let voice = args["voice"] as? String

    let speechConfig: SPXSpeechConfiguration
    if let key = subscriptionKey, !key.isEmpty {
      speechConfig = try SPXSpeechConfiguration(subscription: key, region: region)
    } else if let authToken = token, !authToken.isEmpty {
      speechConfig = try SPXSpeechConfiguration(authorizationToken: authToken, region: region)
    } else {
      throw NSError(
        domain: "AzureSpeechBadArgs", code: 0,
        userInfo: [NSLocalizedDescriptionKey: "Either subscriptionKey or token is required"])
    }
    speechConfig.speechSynthesisLanguage = language
    if let voice = voice, !voice.isEmpty {
      speechConfig.speechSynthesisVoiceName = voice
    }

    let boundaryLock = NSLock()
    var wordBoundaries: [[String: Any]] = []

    let synthesizer = try SPXSpeechSynthesizer(
      speechConfiguration: speechConfig, audioConfiguration: nil)

    synthesizer.addSynthesisWordBoundaryEventHandler { _, eventArgs in
      let entry: [String: Any] = [
        "text": eventArgs.text,
        "audioOffset": Int64(clamping: eventArgs.audioOffset),
        "duration": Int64(eventArgs.duration * 10_000_000),
      ]
      boundaryLock.lock()
      wordBoundaries.append(entry)
      boundaryLock.unlock()
    }

    // Hold the concurrency slot until synchronous speakText(_:) actually exits
    // so repeated timeouts cannot accumulate > maxConcurrentCalls live SDK calls.
    defer { callState.releaseSlot() }
    let result = try synthesizer.speakText(text)
    if result.reason == SPXResultReason.synthesizingAudioCompleted {
      guard let audio = result.audioData, !audio.isEmpty else {
        callState.finish(
          FlutterError(
            code: "azure_speech_error", message: "Empty synthesis audio", details: nil))
        return
      }
      boundaryLock.lock()
      let capturedBoundaries = wordBoundaries
      boundaryLock.unlock()
      callState.finish([
        "audio": FlutterStandardTypedData(bytes: audio),
        "wordBoundaries": capturedBoundaries,
      ])
      return
    }

    if result.reason == SPXResultReason.canceled {
      let cancellationDetails = try? SPXSpeechSynthesisCancellationDetails(
        fromCanceledSynthesisResult: result)
      let msg = "\(String(describing: cancellationDetails?.reason)): \(cancellationDetails?.errorDetails ?? "")"
      callState.finish(
        FlutterError(code: "azure_speech_error", message: msg, details: nil))
      return
    }

    callState.finish(
      FlutterError(
        code: "azure_speech_error",
        message: "Unexpected synthesis result reason",
        details: nil))
  }
}
