import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/data/apple_sign_in_service.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fixtures/test_api_client.dart';
import '_auth_controller_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(setupAuthControllerTestEnv);

  group('build (loadInitialAuthState)', () {
    test('returns AuthSignedOut on success', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      final state = await container.read(authCtrlProvider.future);
      expect(state, isA<AuthSignedOut>());
    });

    test('returns AuthSignedIn when session exists', () async {
      final repo = FakeAuthRepository(
        initialState: const AuthSignedIn(profile: kTestUserProfile),
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      final state = await container.read(authCtrlProvider.future);
      expect(state, isA<AuthSignedIn>());
      expect((state as AuthSignedIn).profile.id, 'u1');
    });

    test('rethrows when loadInitialAuthState fails', () async {
      final repo = FakeAuthRepository(
        initialStateError: StateError('storage corrupt'),
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await expectLater(
        container.read(authCtrlProvider.future),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('cancelSignIn', () {
    test('resets to AuthSignedOut when OTP flow is in progress', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(authCtrlProvider.notifier).sendOtp(email: 'a@b.com');
      expect(container.read(authCtrlProvider).value, isA<AuthAwaitingOtp>());

      container.read(authCtrlProvider.notifier).cancelSignIn();
      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('resets to AuthSignedOut when PKCE flow is in progress', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = AsyncData(
        AuthSigningInWebPkce(
          oauthState: 's',
          codeVerifier: 'v',
          redirectUri: 'enjoyplayer://auth/callback',
          startedAt: DateTime.now(),
        ),
      );

      notifier.cancelSignIn();
      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('does not change state when already signed out', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      container.read(authCtrlProvider.notifier).cancelSignIn();
      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('does not change state when signed in', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = const AsyncData(AuthSignedIn(profile: kTestUserProfile));

      notifier.cancelSignIn();
      expect(container.read(authCtrlProvider).value, isA<AuthSignedIn>());
    });
  });

  group('signInWithGoogle', () {
    test('transitions to AuthSignedIn on success', () async {
      final repo = FakeAuthRepository();
      final google = FakeGoogleSignInService(idToken: 'tok-123');
      final container = authTestContainer(repo: repo, google: google);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(authCtrlProvider.notifier).signInWithGoogle();

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthSignedIn>());
      expect((state as AuthSignedIn).profile.id, 'u1');
    });

    test('returns silently when user cancels (null idToken)', () async {
      final repo = FakeAuthRepository();
      final google = FakeGoogleSignInService(idToken: null);
      final container = authTestContainer(repo: repo, google: google);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(authCtrlProvider.notifier).signInWithGoogle();

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('rethrows AuthFailure from repository', () async {
      final repo = FakeAuthRepository(
        signInGoogleError: const AuthFailure(
          'bad token',
          code: AuthFailureCode.invalidCredentials,
        ),
      );
      final google = FakeGoogleSignInService(idToken: 'tok');
      final container = authTestContainer(repo: repo, google: google);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await expectLater(
        container.read(authCtrlProvider.notifier).signInWithGoogle(),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.code,
            'code',
            AuthFailureCode.invalidCredentials,
          ),
        ),
      );
    });

    test('wraps generic exception in AuthFailure with unknown code', () async {
      final repo = FakeAuthRepository(
        signInGoogleError: StateError('network down'),
      );
      final google = FakeGoogleSignInService(idToken: 'tok');
      final container = authTestContainer(repo: repo, google: google);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await expectLater(
        container.read(authCtrlProvider.notifier).signInWithGoogle(),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.code,
            'code',
            AuthFailureCode.unknown,
          ),
        ),
      );
    });

    test(
      'aborts silently when cancelled mid-flight (generation mismatch)',
      () async {
        final repo = FakeAuthRepository(
          sendOtpDelay: const Duration(milliseconds: 50),
        );
        final google = FakeGoogleSignInService(idToken: 'tok');
        final container = authTestContainer(repo: repo, google: google);
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final notifier = container.read(authCtrlProvider.notifier);

        final future = notifier.signInWithGoogle();
        notifier.cancelSignIn();
        await future;

        expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
      },
    );
  });

  group('signInWithApple', () {
    test('transitions to AuthSignedIn on success', () async {
      final repo = FakeAuthRepository();
      final apple = FakeAppleSignInService(
        credentials: const AppleSignInCredentials(
          identityToken: 'id-tok',
          authorizationCode: 'auth-code',
          fullName: {'givenName': 'Jane', 'familyName': 'Doe'},
        ),
      );
      final container = authTestContainer(repo: repo, apple: apple);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(authCtrlProvider.notifier).signInWithApple();

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthSignedIn>());
      expect((state as AuthSignedIn).profile.id, 'u1');
    });

    test('returns silently when user cancels (null credentials)', () async {
      final repo = FakeAuthRepository();
      final apple = FakeAppleSignInService(credentials: null);
      final container = authTestContainer(repo: repo, apple: apple);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(authCtrlProvider.notifier).signInWithApple();

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('returns silently on AuthorizationErrorCode.canceled', () async {
      final repo = FakeAuthRepository();
      final apple = FakeAppleSignInService(
        signInError: const SignInWithAppleAuthorizationException(
          code: AuthorizationErrorCode.canceled,
          message: 'User canceled',
        ),
      );
      final container = authTestContainer(repo: repo, apple: apple);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(authCtrlProvider.notifier).signInWithApple();

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('throws AuthFailure on non-canceled authorization error', () async {
      final repo = FakeAuthRepository();
      final apple = FakeAppleSignInService(
        signInError: const SignInWithAppleAuthorizationException(
          code: AuthorizationErrorCode.failed,
          message: 'Something went wrong',
        ),
      );
      final container = authTestContainer(repo: repo, apple: apple);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await expectLater(
        container.read(authCtrlProvider.notifier).signInWithApple(),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.code,
            'code',
            AuthFailureCode.invalidCredentials,
          ),
        ),
      );
    });

    test('rethrows AuthFailure from repository', () async {
      final repo = FakeAuthRepository(
        signInAppleError: const AuthFailure(
          'server rejected',
          code: AuthFailureCode.serverError,
        ),
      );
      final apple = FakeAppleSignInService(
        credentials: const AppleSignInCredentials(
          identityToken: 'id-tok',
          authorizationCode: 'auth-code',
        ),
      );
      final container = authTestContainer(repo: repo, apple: apple);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await expectLater(
        container.read(authCtrlProvider.notifier).signInWithApple(),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.code,
            'code',
            AuthFailureCode.serverError,
          ),
        ),
      );
    });

    test('wraps generic exception in AuthFailure with unknown code', () async {
      final repo = FakeAuthRepository();
      final apple = FakeAppleSignInService(
        signInError: StateError('unexpected'),
      );
      final container = authTestContainer(repo: repo, apple: apple);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await expectLater(
        container.read(authCtrlProvider.notifier).signInWithApple(),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.code,
            'code',
            AuthFailureCode.unknown,
          ),
        ),
      );
    });

    test('aborts silently when cancelled mid-flight', () async {
      final repo = FakeAuthRepository();
      final apple = FakeAppleSignInService(
        credentials: const AppleSignInCredentials(
          identityToken: 'id-tok',
          authorizationCode: 'auth-code',
        ),
      );
      final container = authTestContainer(repo: repo, apple: apple);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);

      final future = notifier.signInWithApple();
      notifier.cancelSignIn();
      await future;

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test(
      'aborts silently when AuthFailure arrives after cancel mid-flight',
      () async {
        final gate = Completer<void>();
        final repo = FakeAuthRepository(
          signInAppleGate: gate,
          signInAppleError: const AuthFailure(
            'server rejected',
            code: AuthFailureCode.serverError,
          ),
        );
        final apple = FakeAppleSignInService(
          credentials: const AppleSignInCredentials(
            identityToken: 'id-tok',
            authorizationCode: 'auth-code',
          ),
        );
        final container = authTestContainer(repo: repo, apple: apple);
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final notifier = container.read(authCtrlProvider.notifier);

        final future = notifier.signInWithApple();
        notifier.cancelSignIn();
        gate.complete();
        await future;

        expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
      },
    );
  });
}
