import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/network/proxy/proxy_http_overrides.dart';
import 'package:enjoy_player/core/network/proxy/proxy_providers.dart';
import 'package:enjoy_player/core/riverpod/app_retry_policy.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/app.dart';
import 'package:enjoy_player/features/credits/application/credits_packages_provider.dart';
import 'package:enjoy_player/features/credits/application/credits_usage_provider.dart';
import 'package:enjoy_player/features/lookup/application/lookup_section_providers.dart';
import 'package:enjoy_player/features/player/application/open_media_provider.dart';
import 'package:enjoy_player/features/player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sqlite3/sqlite3.dart';

void main() {
  group('noProviderRetry', () {
    test('always returns null even for transient errors', () {
      expect(noProviderRetry(0, const SocketException('offline')), isNull);
      expect(noProviderRetry(1, TimeoutException('slow')), isNull);
      expect(
        noProviderRetry(
          0,
          const ApiException(message: 'boom', statusCode: 503),
        ),
        isNull,
      );
    });
  });

  group('appProviderRetryPolicy', () {
    test('retries transient transport errors up to twice with backoff', () {
      final transient = <Object>[
        const SocketException('network unreachable'),
        TimeoutException('timed out'),
        const HttpException('connection reset'),
        http.ClientException('socket closed'),
      ];

      for (final error in transient) {
        expect(
          appProviderRetryPolicy(0, error),
          const Duration(milliseconds: 500),
          reason: '$error retry 0',
        );
        expect(
          appProviderRetryPolicy(1, error),
          const Duration(milliseconds: 1500),
          reason: '$error retry 1',
        );
        expect(
          appProviderRetryPolicy(2, error),
          isNull,
          reason: '$error retry 2',
        );
        expect(
          appProviderRetryPolicy(3, error),
          isNull,
          reason: '$error retry 3',
        );
      }
    });

    test('retries 5xx ApiException except 501', () {
      for (final code in [500, 502, 503, 504, 522]) {
        final err = ApiException(message: 'server', statusCode: code);
        expect(
          appProviderRetryPolicy(0, err),
          const Duration(milliseconds: 500),
          reason: 'HTTP $code retry 0',
        );
        expect(
          appProviderRetryPolicy(1, err),
          const Duration(milliseconds: 1500),
          reason: 'HTTP $code retry 1',
        );
        expect(appProviderRetryPolicy(2, err), isNull, reason: 'HTTP $code');
      }

      expect(
        appProviderRetryPolicy(
          0,
          const ApiException(message: 'not implemented', statusCode: 501),
        ),
        isNull,
      );
    });

    test('returns null for non-retryable domain, 4xx, sqlite, and Errors', () {
      final nonRetryable = <Object>[
        const FileFailure('missing'),
        const NetworkFailure('bad', statusCode: 503),
        const AuthFailure('revoked', code: AuthFailureCode.sessionRevoked),
        const CreditsFailure('empty'),
        const ProviderBillingFailure('billing'),
        const SubscriptionConflictFailure('conflict'),
        const ApiException(message: 'bad request', statusCode: 400),
        const ApiException(message: 'unauthorized', statusCode: 401),
        const ApiException(message: 'payment required', statusCode: 402),
        const ApiException(message: 'forbidden', statusCode: 403),
        const ApiException(message: 'not found', statusCode: 404),
        const ApiException(message: 'unprocessable', statusCode: 422),
        const ApiException(message: 'rate limited', statusCode: 429),
        const ApiException(message: 'unknown'),
        SqliteException(extendedResultCode: 1, message: 'SQL logic error'),
        const FormatException('bad json'),
        ArgumentError('bad arg'),
        StateError('bad state'),
        AssertionError('bad invariant'),
        Exception('generic exception'),
      ];

      for (final error in nonRetryable) {
        expect(
          appProviderRetryPolicy(0, error),
          isNull,
          reason: '$error must not retry',
        );
      }
    });

    test('explicit noProviderRetry overrides container retry policy', () {
      fakeAsync((async) {
        var optOutCalls = 0;
        final optOut = FutureProvider<int>((ref) async {
          optOutCalls++;
          throw const SocketException('offline');
        }, retry: noProviderRetry);

        final container = ProviderContainer(retry: appProviderRetryPolicy);
        try {
          Object? caught;
          unawaited(
            container
                .read(optOut.future)
                .then<void>(
                  (_) {},
                  onError: (Object error) {
                    caught = error;
                  },
                ),
          );
          async.flushMicrotasks();
          expect(caught, isA<SocketException>());
          async.elapse(const Duration(milliseconds: 700));
          expect(optOutCalls, 1);
        } finally {
          container.dispose();
        }
      });
    });

    test(
      'paid, lookup, billing, open-media, and recovery providers opt out',
      () {
        expect(openMediaActionProvider('m1').retry, same(noProviderRetry));
        expect(
          openMediaLaunchProvider(
            const PlayerLaunchRequest(mediaId: 'm1'),
          ).retry,
          same(noProviderRetry),
        );
        expect(
          lookupSheetTranslationProvider(
            const LookupTranslationParams(
              text: 'hi',
              sourceLanguage: 'en',
              targetLanguage: 'zh',
            ),
          ).retry,
          same(noProviderRetry),
        );
        expect(
          lookupSheetContextualProvider(
            const LookupContextualParams(
              text: 'hi',
              sourceLanguage: 'en',
              targetLanguage: 'zh',
              context: 'ctx',
            ),
          ).retry,
          same(noProviderRetry),
        );
        expect(
          lookupSheetDictionaryProvider(
            const LookupDictionaryParams(
              text: 'hi',
              sourceLanguage: 'en',
              targetLanguage: 'zh',
            ),
          ).retry,
          same(noProviderRetry),
        );
        expect(creditsPackagesProvider.retry, same(noProviderRetry));
        expect(subscriptionStatusProvider.retry, same(noProviderRetry));
        expect(creditsUsagePageProvider.retry, same(noProviderRetry));
        expect(recoveryResetResultProvider.retry, same(noProviderRetry));
      },
    );

    test(
      'systemProxyCoordinatorProvider overrideWith disposes coordinator',
      () {
        final coordinator = SystemProxyCoordinator();
        final container = ProviderContainer(
          overrides: [
            systemProxyCoordinatorProvider.overrideWith((ref) {
              ref.onDispose(coordinator.dispose);
              return coordinator;
            }),
          ],
        );

        expect(
          container.read(systemProxyCoordinatorProvider),
          same(coordinator),
        );
        container.dispose();
        expect(() => coordinator.resolved.addListener(() {}), throwsStateError);
      },
    );
  });
}
