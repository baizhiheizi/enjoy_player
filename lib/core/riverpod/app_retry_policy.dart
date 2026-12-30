/// App-wide Riverpod 3 retry policy and opt-out helper.
library;

import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:http/http.dart' as http;
import 'package:sqlite3/sqlite3.dart';

/// Disables automatic Riverpod retries for a specific provider.
Duration? noProviderRetry(int retryCount, Object error) => null;

/// Retries only transient transport and 5xx HTTP failures (excluding 501) up to
/// two attempts with bounded backoff; returns `null` for domain, 4xx, SQLite,
/// format, and programmer errors.
Duration? appProviderRetryPolicy(int retryCount, Object error) {
  if (retryCount >= 2) return null;
  if (error is Error) return null;
  if (error is AppFailure) return null;
  if (error is SqliteException) return null;
  if (error is FormatException) return null;
  if (error is ApiException) {
    final code = error.statusCode;
    if (code != null && code >= 500 && code < 600 && code != 501) {
      return _backoffDelay(retryCount);
    }
    return null;
  }
  if (error is SocketException ||
      error is TimeoutException ||
      error is HttpException ||
      error is http.ClientException) {
    return _backoffDelay(retryCount);
  }
  return null;
}

Duration _backoffDelay(int retryCount) => retryCount == 0
    ? const Duration(milliseconds: 500)
    : const Duration(milliseconds: 1500);
