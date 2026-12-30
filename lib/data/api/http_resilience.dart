/// Shared HTTP timeout profiles, cancellation tokens, and retry helpers.
library;

import 'dart:async';
import 'dart:io' show SocketException;
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:meta/meta.dart';

const Duration kRestRequestTimeout = Duration(seconds: 30);
const Duration kUploadRequestTimeout = Duration(seconds: 120);
const Duration kSseIdleTimeout = Duration(seconds: 90);
const Duration kManifestRequestTimeout = Duration(seconds: 20);
const Duration kLlmRequestTimeout = Duration(seconds: 90);

const int kDefaultGetMaxRetries = 2;
const Duration kDefaultRetryBaseDelay = Duration(milliseconds: 250);
const Duration kDefaultRetryMaxDelay = Duration(seconds: 4);

typedef RetryDelayFn = Future<void> Function(
  Duration delay,
  HttpCancelToken? cancelToken,
);

/// Cooperative cancellation signal compatible with `package:http` abortable requests.
///
/// Uses a removable listener registry instead of attaching closures to
/// [abortTrigger] so long-lived keep-alive tokens never retain per-request state.
final class HttpCancelToken {
  final Completer<void> _completer = Completer<void>();
  final Set<void Function()> _listeners = <void Function()>{};

  bool get isCancelled => _completer.isCompleted;

  Future<void> get abortTrigger => _completer.future;

  @visibleForTesting
  int get listenerCount => _listeners.length;

  void addListener(void Function() listener) {
    if (isCancelled) {
      listener();
      return;
    }
    _listeners.add(listener);
  }

  void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }

  void cancel() {
    if (_completer.isCompleted) return;
    _completer.complete();
    final snapshot = List<void Function()>.of(_listeners);
    _listeners.clear();
    for (final listener in snapshot) {
      listener();
    }
  }

  void throwIfCancelled([Uri? uri]) {
    if (isCancelled) {
      throw http.RequestAbortedException(uri);
    }
  }
}

/// Matches the backend gateway fallback policy: retry 429 and 5xx except 501.
bool isTransientHttpStatus(int statusCode) =>
    statusCode == 429 || (statusCode >= 500 && statusCode != 501);

bool isTransientTransportError(Object error) {
  if (error is http.RequestAbortedException) return false;
  return error is SocketException ||
      error is TimeoutException ||
      error is http.ClientException;
}

/// Computes bounded exponential backoff with jitter, honoring numeric `Retry-After`.
Duration computeRetryDelay({
  required int attempt,
  Duration baseDelay = kDefaultRetryBaseDelay,
  Duration maxDelay = kDefaultRetryMaxDelay,
  String? retryAfterHeader,
  math.Random? random,
}) {
  if (retryAfterHeader != null) {
    final seconds = int.tryParse(retryAfterHeader.trim());
    if (seconds != null && seconds > 0) {
      final requested = Duration(seconds: seconds);
      return requested <= maxDelay ? requested : maxDelay;
    }
  }

  final clampedAttempt = attempt < 0 ? 0 : (attempt > 10 ? 10 : attempt);
  final rawMs = baseDelay.inMilliseconds * (1 << clampedAttempt);
  final cappedMs = math.min(rawMs, maxDelay.inMilliseconds);
  final rng = random ?? math.Random();
  // Half-jitter keeps retries bounded while spreading thundering herds.
  final jitteredMs = (cappedMs * (0.5 + 0.5 * rng.nextDouble())).round();
  return Duration(milliseconds: math.max(1, jitteredMs));
}

Future<void> defaultRetryDelay(
  Duration delay,
  HttpCancelToken? cancelToken,
) async {
  if (cancelToken == null) {
    await Future<void>.delayed(delay);
    return;
  }
  cancelToken.throwIfCancelled();

  final completer = Completer<void>();
  final timer = Timer(delay, () {
    if (!completer.isCompleted) completer.complete();
  });
  void onCancel() {
    timer.cancel();
    if (!completer.isCompleted) {
      completer.completeError(http.RequestAbortedException());
    }
  }

  cancelToken.addListener(onCancel);
  try {
    await completer.future;
  } finally {
    timer.cancel();
    cancelToken.removeListener(onCancel);
  }
}

/// Builds a per-attempt abort trigger that fires on timeout, [cancelToken], or [parentToken].
({Future<void> trigger, void Function() abort, void Function() dispose})
createAttemptAbort({
  HttpCancelToken? cancelToken,
  HttpCancelToken? parentToken,
}) {
  final attempt = Completer<void>();
  var disposed = false;

  void complete() {
    if (!disposed && !attempt.isCompleted) {
      attempt.complete();
    }
  }

  cancelToken?.addListener(complete);
  parentToken?.addListener(complete);

  return (
    trigger: attempt.future,
    abort: complete,
    dispose: () {
      disposed = true;
      cancelToken?.removeListener(complete);
      parentToken?.removeListener(complete);
    },
  );
}

bool _isAnyCancelled(HttpCancelToken? a, HttpCancelToken? b) =>
    (a?.isCancelled ?? false) || (b?.isCancelled ?? false);

/// Sends a single [http.BaseRequest] with explicit [timeout] and abort propagation.
Future<http.StreamedResponse> sendWithTimeout(
  http.Client client,
  http.BaseRequest request, {
  required Duration timeout,
  void Function()? onTimeoutAbort,
  HttpCancelToken? cancelToken,
  HttpCancelToken? parentToken,
}) async {
  if (_isAnyCancelled(cancelToken, parentToken)) {
    throw http.RequestAbortedException(request.url);
  }
  try {
    return await client
        .send(request)
        .timeout(
          timeout,
          onTimeout: () {
            onTimeoutAbort?.call();
            throw TimeoutException(
              'HTTP request timed out after ${timeout.inMilliseconds}ms',
              timeout,
            );
          },
        );
  } on http.RequestAbortedException {
    rethrow;
  } catch (e) {
    if (_isAnyCancelled(cancelToken, parentToken)) {
      throw http.RequestAbortedException(request.url);
    }
    rethrow;
  }
}

/// Runs an idempotent GET operation with bounded jittered exponential backoff.
Future<http.Response> sendGetWithRetry({
  required http.Client client,
  required Uri uri,
  Map<String, String> headers = const {},
  Duration timeout = kRestRequestTimeout,
  int maxRetries = kDefaultGetMaxRetries,
  HttpCancelToken? cancelToken,
  HttpCancelToken? parentToken,
  RetryDelayFn? retryDelay,
  math.Random? random,
}) async {
  final delayFn = retryDelay ?? defaultRetryDelay;
  final effectiveMaxRetries = maxRetries < 0 ? 0 : maxRetries;

  for (var attempt = 0; ; attempt++) {
    cancelToken?.throwIfCancelled(uri);
    parentToken?.throwIfCancelled(uri);

    final abort = createAttemptAbort(
      cancelToken: cancelToken,
      parentToken: parentToken,
    );
    final request = http.AbortableRequest(
      'GET',
      uri,
      abortTrigger: abort.trigger,
    )..headers.addAll(headers);

    try {
      final streamed = await sendWithTimeout(
        client,
        request,
        timeout: timeout,
        onTimeoutAbort: abort.abort,
        cancelToken: cancelToken,
        parentToken: parentToken,
      );
      final bodyBytes = await streamed.stream.toBytes().timeout(
        timeout,
        onTimeout: () {
          abort.abort();
          throw TimeoutException(
            'HTTP response body timed out after ${timeout.inMilliseconds}ms',
            timeout,
          );
        },
      );
      final response = http.Response.bytes(
        bodyBytes,
        streamed.statusCode,
        headers: streamed.headers,
        request: request,
      );

      if (attempt < effectiveMaxRetries &&
          isTransientHttpStatus(response.statusCode)) {
        final delay = computeRetryDelay(
          attempt: attempt,
          retryAfterHeader: response.headers['retry-after'],
          random: random,
        );
        await delayFn(delay, cancelToken ?? parentToken);
        continue;
      }
      return response;
    } catch (e) {
      if (attempt >= effectiveMaxRetries ||
          !isTransientTransportError(e) ||
          _isAnyCancelled(cancelToken, parentToken)) {
        rethrow;
      }
      final delay = computeRetryDelay(attempt: attempt, random: random);
      await delayFn(delay, cancelToken ?? parentToken);
    } finally {
      abort.dispose();
    }
  }
}

/// Wraps an SSE byte stream with an idle timeout and cooperative cancellation.
Stream<List<int>> guardSseByteStream(
  Stream<List<int>> source, {
  required Duration idleTimeout,
  required Uri uri,
  HttpCancelToken? cancelToken,
  HttpCancelToken? parentToken,
}) {
  final timed = source.timeout(
    idleTimeout,
    onTimeout: (sink) {
      sink.addError(
        TimeoutException(
          'SSE stream idle for ${idleTimeout.inMilliseconds}ms',
          idleTimeout,
        ),
      );
      sink.close();
    },
  );
  if (cancelToken == null && parentToken == null) return timed;

  late StreamController<List<int>> controller;
  StreamSubscription<List<int>>? sub;
  var closed = false;
  late final void Function() abortStream;

  void removeCancelListeners() {
    cancelToken?.removeListener(abortStream);
    parentToken?.removeListener(abortStream);
  }

  abortStream = () {
    if (closed) return;
    closed = true;
    removeCancelListeners();
    unawaited(sub?.cancel());
    controller.addError(http.RequestAbortedException(uri));
    unawaited(controller.close());
  };

  controller = StreamController<List<int>>(
    onListen: () {
      if (_isAnyCancelled(cancelToken, parentToken)) {
        abortStream();
        return;
      }
      cancelToken?.addListener(abortStream);
      parentToken?.addListener(abortStream);
      sub = timed.listen(
        (chunk) {
          if (!closed) controller.add(chunk);
        },
        onError: (Object error, StackTrace st) {
          if (!closed) controller.addError(error, st);
        },
        onDone: () {
          if (!closed) {
            closed = true;
            removeCancelListeners();
            unawaited(controller.close());
          }
        },
        cancelOnError: false,
      );
    },
    onCancel: () {
      closed = true;
      removeCancelListeners();
      return sub?.cancel();
    },
  );
  return controller.stream;
}
