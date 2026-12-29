/// Exception and SSE-error to [CraftFailure] mapping for the Craft 2.0 flow.
library;

import 'dart:io';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';

/// Maps a `craft` SSE `error` event to a typed [CraftFailure].
///
/// The raw SSE message text never reaches the user (spec FR-022); it is
/// only inspected for the credits keyword because the worker signals
/// credit exhaustion through message copy as well as the status code.
CraftFailure craftFailureFromSseError(
  String message,
  int? statusCode, {
  String? error,
}) {
  final combined = (error == null || error.isEmpty)
      ? message
      : '$error $message';
  if (statusCode == 402 || combined.toLowerCase().contains('credit')) {
    return CraftCreditsFailure(CreditsFailure(message));
  }
  if (statusCode == 403 && _mentionsProRequired(combined)) {
    return const CraftProRequiredFailure();
  }
  if (statusCode == 422 || statusCode == 400) {
    return const CraftEmptyTranscriptFailure();
  }
  return const CraftTranslateFailure();
}

/// Maps an exception thrown by a Craft pipeline call to a typed
/// [CraftFailure]. [isVoice] selects the voice-input default
/// ([CraftAsrFailure]) over the text-input default
/// ([CraftTranslateFailure]).
CraftFailure mapCraftFailure(Object error, {required bool isVoice}) {
  if (error is CreditsFailure) return CraftCreditsFailure(error);
  if (error is ApiException && error.statusCode == 402) {
    return CraftCreditsFailure(CreditsFailure.fromApiException(error));
  }
  if (error is ApiException &&
      error.statusCode == 403 &&
      _isApiProRequired(error)) {
    return const CraftProRequiredFailure();
  }
  if (error is SocketException) return const CraftOfflineFailure();
  if (error is ApiException && error.statusCode == 401) {
    return const CraftSignInRequiredFailure();
  }
  return isVoice ? const CraftAsrFailure() : const CraftTranslateFailure();
}

bool _mentionsProRequired(String value) {
  final lower = value.toLowerCase();
  return lower.contains('pro_required') || lower.contains('pro subscription');
}

bool _isApiProRequired(ApiException error) {
  if (_mentionsProRequired(error.message)) return true;
  final body = error.body;
  if (body is String) return _mentionsProRequired(body);
  if (body is Map) {
    final code = body['code']?.toString() ?? '';
    final err = body['error']?.toString() ?? '';
    return _mentionsProRequired('$code $err');
  }
  return false;
}
