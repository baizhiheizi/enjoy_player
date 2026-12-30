package dev.enjoy_player.azure_speech

import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import com.microsoft.cognitiveservices.speech.*
import com.microsoft.cognitiveservices.speech.audio.AudioConfig
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException
import java.util.concurrent.atomic.AtomicBoolean

class AzureSpeechPlugin : FlutterPlugin, MethodCallHandler {
  private companion object {
    const val OPERATION_TIMEOUT_SECONDS = 55L
    const val MAX_WORKERS = 2
    const val MAX_QUEUE_CAPACITY = 16

    fun remainingBudgetMs(deadlineMs: Long, nowMs: Long): Long = deadlineMs - nowMs
  }

  private lateinit var channel: MethodChannel
  private var executor: ThreadPoolExecutor? = null
  private val mainHandler = Handler(Looper.getMainLooper())

  @Volatile
  private var detached = false

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    detached = false
    executor = ThreadPoolExecutor(
      MAX_WORKERS,
      MAX_WORKERS,
      30L,
      TimeUnit.SECONDS,
      LinkedBlockingQueue(MAX_QUEUE_CAPACITY),
    ).apply {
      allowCoreThreadTimeOut(true)
    }
    channel = MethodChannel(binding.binaryMessenger, "azure_speech")
    channel.setMethodCallHandler(this)
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    detached = true
    channel.setMethodCallHandler(null)
    executor?.shutdownNow()
    executor = null
  }

  override fun onMethodCall(call: MethodCall, result: Result) {
    @Suppress("UNCHECKED_CAST")
    val args = call.arguments as? Map<String, Any?>
    if (args == null) {
      result.error("bad_args", "Expected map arguments", null)
      return
    }
    if (call.method != "assess" && call.method != "transcribe" && call.method != "synthesize") {
      result.notImplemented()
      return
    }
    val activeExecutor = executor
    if (detached || activeExecutor == null) {
      result.error("cancelled", "Azure Speech plugin detached", null)
      return
    }

    val deadlineMs =
      SystemClock.elapsedRealtime() + TimeUnit.SECONDS.toMillis(OPERATION_TIMEOUT_SECONDS)
    val replied = AtomicBoolean(false)
    fun postReply(block: () -> Unit) {
      if (detached || !replied.compareAndSet(false, true)) return
      mainHandler.post {
        if (!detached) block()
      }
    }

    try {
      activeExecutor.execute {
        if (detached) return@execute
        // Reject expired queued jobs before touching audio files or calling the SDK.
        if (remainingBudgetMs(deadlineMs, SystemClock.elapsedRealtime()) <= 0L) {
          postReply { result.error("timeout", "Azure Speech request timed out while queued", null) }
          return@execute
        }
        try {
          val payload: Any = when (call.method) {
            "assess" -> assess(args, deadlineMs)
            "transcribe" -> transcribe(args, deadlineMs)
            else -> synthesize(args, deadlineMs)
          }
          postReply { result.success(payload) }
        } catch (e: InterruptedException) {
          Thread.currentThread().interrupt()
          postReply { result.error("cancelled", "Azure Speech request cancelled", null) }
        } catch (e: TimeoutException) {
          postReply { result.error("timeout", "Azure Speech request timed out", null) }
        } catch (e: Exception) {
          val code = mapErrorCode(e)
          postReply { result.error(code, e.message ?: code, null) }
        }
      }
    } catch (_: RejectedExecutionException) {
      postReply { result.error("busy", "Azure Speech worker queue is full", null) }
    }
  }

  private fun requireRemainingBudgetMs(deadlineMs: Long): Long {
    val remaining = remainingBudgetMs(deadlineMs, SystemClock.elapsedRealtime())
    if (remaining <= 0L) {
      throw TimeoutException("Azure Speech request timed out")
    }
    return remaining
  }

  private fun requireString(args: Map<String, Any?>, key: String): String {
    val value = args[key] as? String
    if (value.isNullOrEmpty()) {
      throw BadArgsException("Missing or invalid '$key'")
    }
    return value
  }

  private fun createSpeechConfig(args: Map<String, Any?>, region: String): SpeechConfig {
    val subscriptionKey = args["subscriptionKey"] as? String
    val token = args["token"] as? String
    return if (!subscriptionKey.isNullOrBlank()) {
      SpeechConfig.fromSubscription(subscriptionKey, region)
    } else if (!token.isNullOrBlank()) {
      SpeechConfig.fromAuthorizationToken(token, region)
    } else {
      throw BadArgsException("Either subscriptionKey or token is required")
    }
  }

  private fun toTicksLong(value: Any?): Long =
    when (value) {
      is Long -> value
      is Int -> value.toLong()
      is Number -> value.toLong()
      else -> value?.toString()?.toLongOrNull() ?: 0L
    }

  private fun assess(args: Map<String, Any?>, deadlineMs: Long): String {
    val audioPath = requireString(args, "audioPath")
    val referenceText = requireString(args, "referenceText")
    val language = requireString(args, "language")
    val region = requireString(args, "region")
    val enableProsody = args["enableProsody"] as? Boolean ?: true
    val enableMiscue = args["enableMiscue"] as? Boolean ?: true
    val nbestPhonemeCount = (args["nbestPhonemeCount"] as? Number)?.toInt() ?: 1
    val phonemeAlphabet = args["phonemeAlphabet"] as? String ?: "IPA"
    val granularityStr = args["granularity"] as? String ?: "Phoneme"
    val granularity = parseGranularity(granularityStr)
    requireRemainingBudgetMs(deadlineMs)

    val config = createSpeechConfig(args, region)
    try {
      config.speechRecognitionLanguage = language
      val audioConfig = AudioConfig.fromWavFileInput(audioPath)
      try {
        val pronunciationConfig = PronunciationAssessmentConfig(
          referenceText,
          PronunciationAssessmentGradingSystem.HundredMark,
          granularity,
          enableMiscue,
        )
        try {
          if (enableProsody) {
            pronunciationConfig.enableProsodyAssessment()
          }
          pronunciationConfig.setPhonemeAlphabet(phonemeAlphabet)
          pronunciationConfig.setNBestPhonemeCount(nbestPhonemeCount)

          val recognizer = SpeechRecognizer(config, audioConfig)
          try {
            pronunciationConfig.applyTo(recognizer)
            val speechResult =
              recognizer
                .recognizeOnceAsync()
                .get(requireRemainingBudgetMs(deadlineMs), TimeUnit.MILLISECONDS)
            when (speechResult.reason) {
              ResultReason.RecognizedSpeech -> {
                val json =
                  speechResult.properties.getProperty(
                    PropertyId.SpeechServiceResponse_JsonResult,
                  )
                if (json.isNullOrBlank()) {
                  throw IllegalStateException("Azure returned empty JsonResult property")
                }
                return json
              }
              ResultReason.NoMatch -> {
                throw NoSpeechException()
              }
              else -> {
                val cancel = CancellationDetails.fromResult(speechResult)
                throw IllegalStateException(
                  "${cancel.reason}: ${cancel.errorDetails}",
                )
              }
            }
          } finally {
            recognizer.close()
          }
        } finally {
          pronunciationConfig.close()
        }
      } finally {
        audioConfig.close()
      }
    } finally {
      config.close()
    }
  }

  private fun transcribe(args: Map<String, Any?>, deadlineMs: Long): String {
    val audioPath = requireString(args, "audioPath")
    val language = requireString(args, "language")
    val subscriptionKey = requireString(args, "subscriptionKey")
    val region = requireString(args, "region")
    requireRemainingBudgetMs(deadlineMs)

    val config = SpeechConfig.fromSubscription(subscriptionKey, region)
    try {
      config.speechRecognitionLanguage = language
      val audioConfig = AudioConfig.fromWavFileInput(audioPath)
      try {
        val recognizer = SpeechRecognizer(config, audioConfig)
        try {
          val speechResult =
            recognizer
              .recognizeOnceAsync()
              .get(requireRemainingBudgetMs(deadlineMs), TimeUnit.MILLISECONDS)
          when (speechResult.reason) {
            ResultReason.RecognizedSpeech -> {
              val text = speechResult.text
              if (text.isNullOrBlank()) {
                throw IllegalStateException("Azure returned empty transcription text")
              }
              return text
            }
            ResultReason.NoMatch -> {
              throw NoSpeechException()
            }
            else -> {
              val cancel = CancellationDetails.fromResult(speechResult)
              throw IllegalStateException(
                "${cancel.reason}: ${cancel.errorDetails}",
              )
            }
          }
        } finally {
          recognizer.close()
        }
      } finally {
        audioConfig.close()
      }
    } finally {
      config.close()
    }
  }

  private fun synthesize(args: Map<String, Any?>, deadlineMs: Long): HashMap<String, Any> {
    val text = requireString(args, "text")
    val language = requireString(args, "language")
    val region = requireString(args, "region")
    val voice = args["voice"] as? String
    requireRemainingBudgetMs(deadlineMs)

    val config = createSpeechConfig(args, region)
    try {
      config.speechSynthesisLanguage = language
      if (!voice.isNullOrBlank()) {
        config.speechSynthesisVoiceName = voice
      }
      // Create synthesizer with null AudioConfig to disable auto-playback.
      val synthesizer = SpeechSynthesizer(config, null as AudioConfig?)
      try {
        val boundaryLock = Any()
        val wordBoundaries = ArrayList<HashMap<String, Any>>()
        synthesizer.WordBoundary.addEventListener { _, e ->
          val wb = hashMapOf<String, Any>(
            "text" to (e.text ?: ""),
            "audioOffset" to toTicksLong(e.audioOffset),
            "duration" to toTicksLong(e.duration),
          )
          synchronized(boundaryLock) {
            wordBoundaries.add(wb)
          }
        }

        val speechResult =
          synthesizer
            .SpeakTextAsync(text)
            .get(requireRemainingBudgetMs(deadlineMs), TimeUnit.MILLISECONDS)
        when (speechResult.reason) {
          ResultReason.SynthesizingAudioCompleted -> {
            val audio = speechResult.audioData
            if (audio == null || audio.isEmpty()) {
              throw IllegalStateException("Azure returned empty synthesis audio")
            }
            val captured = synchronized(boundaryLock) {
              ArrayList(wordBoundaries)
            }
            return hashMapOf(
              "audio" to audio,
              "wordBoundaries" to captured,
            )
          }
          else -> {
            val cancel = SpeechSynthesisCancellationDetails.fromResult(speechResult)
            throw IllegalStateException(
              "${cancel.reason}: ${cancel.errorDetails}",
            )
          }
        }
      } finally {
        synthesizer.close()
      }
    } finally {
      config.close()
    }
  }

  private fun parseGranularity(s: String): PronunciationAssessmentGranularity =
    when (s) {
      "Word" -> PronunciationAssessmentGranularity.Word
      "FullText" -> PronunciationAssessmentGranularity.FullText
      else -> PronunciationAssessmentGranularity.Phoneme
    }

  private fun mapErrorCode(e: Exception): String =
    when (e) {
      is BadArgsException -> "bad_args"
      is NoSpeechException -> "no_speech"
      else -> "azure_speech_error"
    }

  private class BadArgsException(message: String) : IllegalArgumentException(message)
  private class NoSpeechException : RuntimeException("No speech detected in the audio.")
}
