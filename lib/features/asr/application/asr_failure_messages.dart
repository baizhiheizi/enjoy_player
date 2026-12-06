/// Maps [AsrAudioExtractionFailureReason] and other ASR failure modes
/// to localized ARB keys consumed by the UI layer.
///
/// The controller is responsible for catching exceptions and looking
/// up the right key. The UI never inspects raw exception types — it
/// only sees the `errorMessage` string on the terminal
/// [AsrGenerationJob].
library;

import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/asr/domain/asr_audio_extraction_failure.dart';
import 'package:enjoy_player/features/asr/domain/asr_long_form_job_exception.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// ARB key for a failure thrown by the ASR capability.
///
/// The AI seam collapses every HTTP status except 401 / 402 into a
/// [NetworkFailure] that carries the status code, so the status decides the
/// copy: a rejection the server answered (rate limit, oversized upload,
/// service outage) never tells the user to check their connection — only a
/// failure with no response at all does. A BYOK provider that refuses the
/// stored key answers 401 too, and [AuthFailure.byokProvider] keeps that
/// apart from an expired Enjoy session so the copy never points at the wrong
/// fix.
String asrProviderFailureMessageKey(Object error) {
  if (error is CreditsFailure) return 'asrErrorCreditsExhausted';
  if (error is ProviderBillingFailure) return 'byokProviderBillingMessage';
  if (error is AuthFailure) return _asrAuthFailureMessageKey(error);
  if (error is AsrLongFormJobException) {
    return asrLongFormFailureMessageKey(error);
  }
  if (error is NetworkFailure) {
    return _asrHttpFailureMessageKey(error.statusCode);
  }
  if (error is TimeoutException ||
      error is SocketException ||
      error is HttpException ||
      error is HandshakeException) {
    return 'asrErrorNetwork';
  }
  return 'asrErrorGeneric';
}

String _asrAuthFailureMessageKey(AuthFailure failure) {
  if (failure.byokProvider) return 'asrErrorProviderAuth';
  return switch (failure.code) {
    AuthFailureCode.sessionRevoked => 'asrErrorSessionExpired',
    AuthFailureCode.rateLimited => 'asrErrorRateLimited',
    AuthFailureCode.serverError => 'asrErrorServiceUnavailable',
    AuthFailureCode.invalidCredentials ||
    AuthFailureCode.unknown => 'asrErrorGeneric',
  };
}

String _asrHttpFailureMessageKey(int? statusCode) => switch (statusCode) {
  null => 'asrErrorNetwork',
  413 => 'asrErrorFileTooLarge',
  429 => 'asrErrorRateLimited',
  >= 500 => 'asrErrorServiceUnavailable',
  _ => 'asrErrorGeneric',
};

/// ARB key for a given extraction failure reason.
String asrExtractionMessageKey(AsrAudioExtractionFailureReason reason) {
  switch (reason) {
    case AsrAudioExtractionFailureReason.ffmpegUnavailable:
      return 'asrErrorFfmpegUnavailable';
    case AsrAudioExtractionFailureReason.noAudioTrack:
      return 'asrErrorNoAudioTrack';
    case AsrAudioExtractionFailureReason.ffmpegFailed:
      return 'asrErrorExtractionFailed';
    case AsrAudioExtractionFailureReason.fileTooLarge:
      return 'asrErrorFileTooLarge';
    case AsrAudioExtractionFailureReason.unsupportedSource:
      return 'asrErrorUnsupportedSource';
  }
}

/// ARB key for Enjoy long-form job failures.
String asrLongFormFailureMessageKey(AsrLongFormJobException e) {
  switch (e.category) {
    case 'billing_exhausted':
    case 'credits_exhausted':
      return 'asrErrorCreditsExhausted';
    case 'unsupported_media':
      return 'asrErrorUnsupportedMedia';
    case 'provider_timeout':
      return 'asrErrorProviderTimeout';
    case 'provider_failure':
      return e.retryable ? 'asrErrorProviderRetryable' : 'asrErrorGeneric';
    case 'cancelled':
      return 'asrStatusCancelled';
    default:
      return e.retryable ? 'asrErrorProviderRetryable' : 'asrErrorGeneric';
  }
}

/// The localized message key for a terminal [AsrGenerationPhase.error]
/// or `cancelled` state. Returns the ARB key, never raw exception text.
String asrPhaseMessageKey(AsrGenerationPhase phase) {
  switch (phase) {
    case AsrGenerationPhase.error:
      return 'asrErrorGeneric';
    case AsrGenerationPhase.cancelled:
      return 'asrStatusCancelled';
    case AsrGenerationPhase.success:
      return 'asrStatusSuccess';
    case AsrGenerationPhase.extracting:
      return 'asrStatusExtracting';
    case AsrGenerationPhase.uploading:
      return 'asrStatusUploading';
    case AsrGenerationPhase.recognizing:
      return 'asrStatusRecognizing';
    case AsrGenerationPhase.polling:
      return 'asrStatusPolling';
    case AsrGenerationPhase.persisting:
      return 'asrStatusSaving';
    case AsrGenerationPhase.idle:
      return '';
  }
}

/// Resolves an ASR message key to localized text at the presentation boundary.
String asrMessageForKey(AppLocalizations l10n, String? key) {
  switch (key) {
    case 'asrStatusExtracting':
      return l10n.asrStatusExtracting;
    case 'asrStatusUploading':
      return l10n.asrStatusUploading;
    case 'asrStatusRecognizing':
      return l10n.asrStatusRecognizing;
    case 'asrStatusPolling':
      return l10n.asrStatusPolling;
    case 'asrStatusSaving':
      return l10n.asrStatusSaving;
    case 'asrStatusSuccess':
      return l10n.asrStatusSuccess;
    case 'asrStatusCancelled':
      return l10n.asrStatusCancelled;
    case 'asrErrorFfmpegUnavailable':
      return l10n.asrErrorFfmpegUnavailable;
    case 'asrErrorNoAudioTrack':
      return l10n.asrErrorNoAudioTrack;
    case 'asrErrorExtractionFailed':
      return l10n.asrErrorExtractionFailed;
    case 'asrErrorFileTooLarge':
      return l10n.asrErrorFileTooLarge;
    case 'asrErrorUnsupportedSource':
      return l10n.asrErrorUnsupportedSource;
    case 'asrErrorUnsupportedMedia':
      return l10n.asrErrorUnsupportedMedia;
    case 'asrErrorProviderTimeout':
      return l10n.asrErrorProviderTimeout;
    case 'asrErrorProviderRetryable':
      return l10n.asrErrorProviderRetryable;
    case 'asrErrorByokMissing':
      return l10n.asrErrorByokMissing;
    case 'asrErrorCreditsExhausted':
      return l10n.asrErrorCreditsExhausted;
    case 'asrErrorProviderAuth':
      return l10n.asrErrorProviderAuth;
    case 'byokProviderBillingMessage':
      return l10n.byokProviderBillingMessage;
    case 'asrErrorSessionExpired':
      return l10n.asrErrorSessionExpired;
    case 'asrErrorRateLimited':
      return l10n.asrErrorRateLimited;
    case 'asrErrorServiceUnavailable':
      return l10n.asrErrorServiceUnavailable;
    case 'asrErrorNetwork':
      return l10n.asrErrorNetwork;
    case 'asrErrorNoSpeech':
      return l10n.asrErrorNoSpeech;
    case 'asrErrorGeneric':
    case null:
      return l10n.asrErrorGeneric;
    default:
      return l10n.asrErrorGeneric;
  }
}
