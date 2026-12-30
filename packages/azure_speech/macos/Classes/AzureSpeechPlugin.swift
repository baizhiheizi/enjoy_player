import Cocoa
import FlutterMacOS
import MicrosoftCognitiveServicesSpeech

public class AzureSpeechPlugin: NSObject, FlutterPlugin {
  private static let operationTimeoutSeconds: TimeInterval = 55.0

  private let workQueue: OperationQueue = {
    let queue = OperationQueue()
    queue.name = "dev.enjoy_player.azure_speech"
    queue.maxConcurrentOperationCount = 4
    queue.qualityOfService = .userInitiated
    return queue
  }()
  private let stateLock = NSLock()
  private var isDisposed = false

  deinit {
    stateLock.lock()
    isDisposed = true
    stateLock.unlock()
    workQueue.cancelAllOperations()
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

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let args = call.arguments as? [String: Any] else {
      result(FlutterError(code: "bad_args", message: "Expected map", details: nil))
      return
    }
    guard call.method == "assess" || call.method == "transcribe" || call.method == "synthesize" else {
      result(FlutterMethodNotImplemented)
      return
    }
    workQueue.addOperation { [weak self] in
      guard let self = self, !self.checkDisposed() else { return }
      do {
        let payload: Any
        switch call.method {
        case "assess":
          payload = try Self.performAssessment(args: args)
        case "transcribe":
          payload = try Self.performTranscription(args: args)
        default:
          payload = try Self.performSynthesis(args: args)
        }
        DispatchQueue.main.async {
          if !self.checkDisposed() { result(payload) }
        }
      } catch let e as NSError where e.domain == "AzureSpeechTimeout" {
        DispatchQueue.main.async {
          if !self.checkDisposed() {
            result(FlutterError(code: "timeout", message: e.localizedDescription, details: nil))
          }
        }
      } catch let e as NSError where e.domain == "AzureSpeechBadArgs" {
        DispatchQueue.main.async {
          if !self.checkDisposed() {
            result(FlutterError(code: "bad_args", message: e.localizedDescription, details: nil))
          }
        }
      } catch let e as NSError where e.domain == "AzureSpeech" {
        let code = e.code == 1 ? "no_speech" : "azure_speech_error"
        DispatchQueue.main.async {
          if !self.checkDisposed() {
            result(FlutterError(code: code, message: e.localizedDescription, details: nil))
          }
        }
      } catch {
        DispatchQueue.main.async {
          if !self.checkDisposed() {
            result(FlutterError(code: "azure_speech_error", message: error.localizedDescription, details: nil))
          }
        }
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

  private static func timeoutError(_ label: String) -> NSError {
    NSError(
      domain: "AzureSpeechTimeout", code: 0,
      userInfo: [NSLocalizedDescriptionKey: "Azure Speech \(label) timed out"])
  }

  private static func performAssessment(args: [String: Any]) throws -> String {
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

    let semaphore = DispatchSemaphore(value: 0)
    let resultLock = NSLock()
    var jsonOut: String?
    var errOut: NSError?

    try speechRecognizer.recognizeOnceAsync { recognitionResult in
      var localJson: String?
      var localErr: NSError?
      if recognitionResult.reason == SPXResultReason.recognizedSpeech {
        localJson = recognitionResult.properties?.getPropertyBy(
          SPXPropertyId.speechServiceResponseJsonResult)
        if (localJson ?? "").isEmpty {
          localErr = NSError(
            domain: "AzureSpeech", code: 2,
            userInfo: [NSLocalizedDescriptionKey: "Empty JsonResult"])
        }
      } else if recognitionResult.reason == SPXResultReason.noMatch {
        localErr = NSError(
          domain: "AzureSpeech", code: 1,
          userInfo: [NSLocalizedDescriptionKey: "No speech detected"])
      } else if recognitionResult.reason == SPXResultReason.canceled {
        let cancellationDetails = try? SPXCancellationDetails(
          fromCanceledRecognitionResult: recognitionResult)
        let msg = "\(String(describing: cancellationDetails?.reason)): \(cancellationDetails?.errorDetails ?? "")"
        localErr = NSError(
          domain: "AzureSpeech", code: 3,
          userInfo: [NSLocalizedDescriptionKey: msg])
      } else {
        localErr = NSError(
          domain: "AzureSpeech", code: 3,
          userInfo: [NSLocalizedDescriptionKey: "Unexpected result reason"])
      }
      resultLock.lock()
      jsonOut = localJson
      errOut = localErr
      resultLock.unlock()
      semaphore.signal()
    }

    if semaphore.wait(timeout: .now() + operationTimeoutSeconds) == .timedOut {
      throw timeoutError("assessment")
    }

    resultLock.lock()
    let capturedJson = jsonOut
    let capturedErr = errOut
    resultLock.unlock()
    if let e = capturedErr { throw e }
    guard let json = capturedJson, !json.isEmpty else {
      throw NSError(
        domain: "AzureSpeech", code: 2,
        userInfo: [NSLocalizedDescriptionKey: "No assessment JSON"])
    }
    return json
  }

  private static func performTranscription(args: [String: Any]) throws -> String {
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

    let semaphore = DispatchSemaphore(value: 0)
    let resultLock = NSLock()
    var textOut: String?
    var errOut: NSError?

    try speechRecognizer.recognizeOnceAsync { recognitionResult in
      var localText: String?
      var localErr: NSError?
      if recognitionResult.reason == SPXResultReason.recognizedSpeech {
        let text = recognitionResult.text ?? ""
        if text.isEmpty {
          localErr = NSError(
            domain: "AzureSpeech", code: 2,
            userInfo: [NSLocalizedDescriptionKey: "Empty transcription text"])
        } else {
          localText = text
        }
      } else if recognitionResult.reason == SPXResultReason.noMatch {
        localErr = NSError(
          domain: "AzureSpeech", code: 1,
          userInfo: [NSLocalizedDescriptionKey: "No speech detected"])
      } else if recognitionResult.reason == SPXResultReason.canceled {
        let cancellationDetails = try? SPXCancellationDetails(
          fromCanceledRecognitionResult: recognitionResult)
        let msg = "\(String(describing: cancellationDetails?.reason)): \(cancellationDetails?.errorDetails ?? "")"
        localErr = NSError(
          domain: "AzureSpeech", code: 3,
          userInfo: [NSLocalizedDescriptionKey: msg])
      } else {
        localErr = NSError(
          domain: "AzureSpeech", code: 3,
          userInfo: [NSLocalizedDescriptionKey: "Unexpected result reason"])
      }
      resultLock.lock()
      textOut = localText
      errOut = localErr
      resultLock.unlock()
      semaphore.signal()
    }

    if semaphore.wait(timeout: .now() + operationTimeoutSeconds) == .timedOut {
      throw timeoutError("transcription")
    }

    resultLock.lock()
    let capturedText = textOut
    let capturedErr = errOut
    resultLock.unlock()
    if let e = capturedErr { throw e }
    guard let text = capturedText, !text.isEmpty else {
      throw NSError(
        domain: "AzureSpeech", code: 2,
        userInfo: [NSLocalizedDescriptionKey: "No transcription text"])
    }
    return text
  }

  private static func performSynthesis(args: [String: Any]) throws -> [String: Any] {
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

    // Wrap synchronous speakText(_:) behind a bounded semaphore wait so a
    // stalled SDK request returns timeout without hanging Flutter.
    let semaphore = DispatchSemaphore(value: 0)
    let resultLock = NSLock()
    var synthesisResult: SPXSpeechSynthesisResult?
    var synthesisError: Error?

    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let res = try synthesizer.speakText(text)
        resultLock.lock()
        synthesisResult = res
        resultLock.unlock()
      } catch {
        resultLock.lock()
        synthesisError = error
        resultLock.unlock()
      }
      semaphore.signal()
    }

    if semaphore.wait(timeout: .now() + operationTimeoutSeconds) == .timedOut {
      throw timeoutError("synthesis")
    }

    resultLock.lock()
    let capturedError = synthesisError
    let capturedResult = synthesisResult
    resultLock.unlock()
    if let error = capturedError { throw error }
    guard let result = capturedResult else {
      throw NSError(
        domain: "AzureSpeech", code: 2,
        userInfo: [NSLocalizedDescriptionKey: "Empty synthesis result"])
    }

    if result.reason == SPXResultReason.synthesizingAudioCompleted {
      guard let audio = result.audioData, !audio.isEmpty else {
        throw NSError(
          domain: "AzureSpeech", code: 2,
          userInfo: [NSLocalizedDescriptionKey: "Empty synthesis audio"])
      }
      boundaryLock.lock()
      let capturedBoundaries = wordBoundaries
      boundaryLock.unlock()
      return [
        "audio": FlutterStandardTypedData(bytes: audio),
        "wordBoundaries": capturedBoundaries,
      ]
    }

    if result.reason == SPXResultReason.canceled {
      let cancellationDetails = try? SPXSpeechSynthesisCancellationDetails(
        fromCanceledSynthesisResult: result)
      let msg = "\(String(describing: cancellationDetails?.reason)): \(cancellationDetails?.errorDetails ?? "")"
      throw NSError(
        domain: "AzureSpeech", code: 3,
        userInfo: [NSLocalizedDescriptionKey: msg])
    }

    throw NSError(
      domain: "AzureSpeech", code: 3,
      userInfo: [NSLocalizedDescriptionKey: "Unexpected synthesis result reason"])
  }
}
