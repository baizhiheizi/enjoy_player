/// Maps ASR failure shapes onto the coarse analytics failure vocabulary.
///
/// Pure functions with no controller state: the long-form worker's failure
/// categories and the provider-side failure objects (`CreditsFailure`,
/// `AuthFailure`, `NetworkFailure`, transport exceptions) become the closed
/// [AnalyticsFailureReason] enum — never raw categories or payloads
/// (spec FR-004).
library;

import 'dart:async' show TimeoutException;
import 'dart:io' show HandshakeException, HttpException, SocketException;

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_failure_reason.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';

/// Maps the worker's long-form failure categories onto the coarse
/// analytics vocabulary (never raw categories in payloads).
AnalyticsFailureReason asrLongFormFailureReason(String category) =>
    switch (category) {
      'billing_exhausted' ||
      'credits_exhausted' => AnalyticsFailureReason.credits,
      'unsupported_media' => AnalyticsFailureReason.local,
      'provider_timeout' => AnalyticsFailureReason.timeout,
      'provider_failure' => AnalyticsFailureReason.server,
      _ => AnalyticsFailureReason.unknown,
    };

/// Coarse analytics reason for a provider-side failure, kept in step with
/// `asrProviderFailureMessageKey` so a server answer is never reported as a
/// connection problem.
///
/// Deliberately status-aware where `analyticsFailureReasonFromAppFailure`
/// stays coarse (every non-5xx `NetworkFailure` reads as `network` there):
/// ASR has to tell a rate limit from an outage from a rejected upload, and
/// the two mappings must keep agreeing on the same status buckets.
AnalyticsFailureReason asrProviderFailureReason(Object error) {
  if (error is CreditsFailure || error is ProviderBillingFailure) {
    return AnalyticsFailureReason.credits;
  }
  if (error is AuthFailure) {
    if (error.byokProvider) return AnalyticsFailureReason.local;
    return switch (error.code) {
      AuthFailureCode.sessionRevoked ||
      AuthFailureCode.invalidCredentials => AnalyticsFailureReason.auth,
      AuthFailureCode.rateLimited ||
      AuthFailureCode.serverError => AnalyticsFailureReason.server,
      AuthFailureCode.unknown => AnalyticsFailureReason.unknown,
    };
  }
  if (error is NetworkFailure) {
    return switch (error.statusCode) {
      null => AnalyticsFailureReason.network,
      408 || 504 => AnalyticsFailureReason.timeout,
      413 => AnalyticsFailureReason.local,
      429 || >= 500 => AnalyticsFailureReason.server,
      _ => AnalyticsFailureReason.unknown,
    };
  }
  if (error is TimeoutException) {
    return AnalyticsFailureReason.timeout;
  }
  if (error is SocketException ||
      error is HttpException ||
      error is HandshakeException) {
    return AnalyticsFailureReason.network;
  }
  return analyticsFailureReasonFromObject(error);
}
