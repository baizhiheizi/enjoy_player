/// Maps [ApiException] responses from the auth API to [AuthFailureCode].
library;

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/api/api_exception.dart';

/// Server explicitly told us the session is no longer valid; we must
/// wipe local tokens. Transient 5xx / network errors keep the session
/// so the next request can retry.
bool shouldRevokeAuthSessionOnApiException(ApiException e) {
  final status = e.statusCode;
  return status == 401 || status == 403;
}

/// Maps an [ApiException] thrown by the auth API to an [AuthFailureCode] so
/// the UI can distinguish "you typed the wrong code" from "the server is down"
/// from "your session expired and we logged you out".
AuthFailureCode authFailureCodeForApiException(ApiException e) {
  final status = e.statusCode;
  if (status == 401 || status == 403) return AuthFailureCode.sessionRevoked;
  if (status == 429) return AuthFailureCode.rateLimited;
  if (status != null && status >= 500) return AuthFailureCode.serverError;
  if (status == 400 || status == 404 || status == 422) {
    return AuthFailureCode.invalidCredentials;
  }
  return AuthFailureCode.unknown;
}
