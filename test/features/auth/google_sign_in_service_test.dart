import 'dart:async';

import 'package:enjoy_player/features/auth/data/google_sign_in_service.dart';
import 'package:enjoy_player/features/auth/domain/auth_platform_support.dart';
import 'package:enjoy_player/features/auth/domain/google_auth_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GoogleSignInService Apple guard', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('nativeGoogleSignInSupported is true on Apple targets once '
        'kGoogleNativeSignInConfiguredOnApple is true, so sign-in UI and service '
        'may call into the native SDK', () {
      expect(kGoogleNativeSignInConfiguredOnApple, isTrue);

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(nativeGoogleSignInSupported, isTrue);

      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(nativeGoogleSignInSupported, isTrue);
    });
  });

  group('GoogleSignInService initialization retry', () {
    setUp(GoogleSignInService.resetInitializationForTest);
    tearDown(GoogleSignInService.resetInitializationForTest);

    test('retries after transient failure and caches after success', () async {
      var attempts = 0;
      await expectLater(
        GoogleSignInService.ensureInitializedForTest(() async {
          attempts++;
          throw StateError('transient init failure');
        }),
        throwsA(isA<StateError>()),
      );
      expect(attempts, 1);

      await GoogleSignInService.ensureInitializedForTest(() async {
        attempts++;
      });
      expect(attempts, 2);

      await GoogleSignInService.ensureInitializedForTest(() async {
        attempts++;
      });
      expect(attempts, 2);
    });

    test(
      'coalesces concurrent callers and resets slot after failure',
      () async {
        final gate = Completer<void>();
        var attempts = 0;

        final first = GoogleSignInService.ensureInitializedForTest(() async {
          attempts++;
          await gate.future;
          throw StateError('network blip');
        });
        final second = GoogleSignInService.ensureInitializedForTest(() async {
          attempts++;
        });

        expect(attempts, 1);
        final firstExpect = expectLater(first, throwsA(isA<StateError>()));
        final secondExpect = expectLater(second, throwsA(isA<StateError>()));
        gate.complete();
        await Future.wait([firstExpect, secondExpect]);

        await GoogleSignInService.ensureInitializedForTest(() async {
          attempts++;
        });
        expect(attempts, 2);
      },
    );
  });
}
