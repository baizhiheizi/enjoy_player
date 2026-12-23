/// Maps typed app failures onto the coarse analytics failure vocabulary.
///
/// The mapping is the single sanctioned place where `AppFailure` variants
/// become a `reason` property value — and it can only emit the closed
/// [AnalyticsFailureReason] enum, never a message or payload (spec FR-004).
///
/// It is deliberately coarse: a `NetworkFailure` that carries an HTTP status
/// reads as `network` unless it is a 5xx. A surface that has to tell a rate
/// limit from an outage from a rejected upload keeps a status-aware refinement
/// beside its own failure mapping (ASR: `asrProviderFailureReason` in
/// `asr_failure_analytics.dart`) — the two must agree on the same status
/// buckets, so change them together.
library;

import 'dart:async' show TimeoutException;

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';

/// Coarse, payload-free failure category for [failure].
AnalyticsFailureReason analyticsFailureReasonFromAppFailure(
  AppFailure failure,
) => switch (failure) {
  NetworkFailure(:final statusCode) =>
    statusCode == 408 || statusCode == 504
        ? AnalyticsFailureReason.timeout
        : statusCode != null && statusCode >= 500
        ? AnalyticsFailureReason.server
        : AnalyticsFailureReason.network,
  CreditsFailure() => AnalyticsFailureReason.credits,
  ProviderBillingFailure() => AnalyticsFailureReason.credits,
  AuthFailure() => AnalyticsFailureReason.auth,
  SubscriptionConflictFailure() => AnalyticsFailureReason.server,
  FileFailure() ||
  UnsupportedImportFileFailure() => AnalyticsFailureReason.local,
};

/// Best-effort category for exceptions outside the [AppFailure] hierarchy
/// (e.g. `TimeoutException` at a journey call site).
AnalyticsFailureReason analyticsFailureReasonFromObject(Object error) {
  if (error is AppFailure) return analyticsFailureReasonFromAppFailure(error);
  if (error is TimeoutException) return AnalyticsFailureReason.timeout;
  return AnalyticsFailureReason.unknown;
}
