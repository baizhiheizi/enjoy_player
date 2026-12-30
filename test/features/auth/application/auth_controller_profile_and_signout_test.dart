import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/auth_repository_provider.dart';
import 'package:enjoy_player/features/auth/data/google_sign_in_service.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/pkce.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fixtures/test_api_client.dart';
import '_auth_controller_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(setupAuthControllerTestEnv);

  group('signOut', () {
    test('clears session and transitions to AuthSignedOut', () async {
      final repo = FakeAuthRepository();
      final google = FakeGoogleSignInService(idToken: 'tok');
      final container = authTestContainer(repo: repo, google: google);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = const AsyncData(AuthSignedIn(profile: kTestUserProfile));

      await notifier.signOut();

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
      expect(repo.clearSessionCalled, isTrue);
      expect(google.signOutCalled, isTrue);
    });

    test('stays signed out even when Google sign-out throws', () async {
      final repo = FakeAuthRepository();
      final google = FakeGoogleSignInService(idToken: 'tok')
        ..signOutError = StateError('google unavailable');
      final container = authTestContainer(repo: repo, google: google);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = const AsyncData(AuthSignedIn(profile: kTestUserProfile));

      await notifier.signOut();

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
      expect(repo.clearSessionCalled, isTrue);
    });

    test('cancels in-progress PKCE flow', () async {
      final repo = FakeAuthRepository();
      final google = FakeGoogleSignInService(idToken: null);
      final container = authTestContainer(repo: repo, google: google);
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

      await notifier.signOut();

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });
  });

  group('refreshProfile', () {
    test('an in-flight profile refresh cannot undo sign-out', () async {
      final gate = Completer<void>();
      final repo = FakeAuthRepository(
        fetchGate: gate,
        initialState: const AuthSignedIn(profile: kTestUserProfile),
        fetchProfileResult: kTestSecondaryUserProfile,
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);
      final auth = container.read(authCtrlProvider.notifier);
      final pending = auth.refreshProfile();
      await auth.signOut();
      gate.complete();
      await pending;
      expect(container.read(accountSessionCtrlProvider).userId, isNull);
    });

    test('updates profile when signed in', () async {
      final repo = FakeAuthRepository(
        fetchProfileResult: kTestSecondaryUserProfile,
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = const AsyncData(AuthSignedIn(profile: kTestUserProfile));

      await notifier.refreshProfile();

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthSignedIn>());
      expect((state as AuthSignedIn).profile.id, 'u2');
    });

    test('does nothing when not signed in', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(authCtrlProvider.notifier).refreshProfile();

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('does nothing when in OTP state', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      await notifier.sendOtp(email: 'a@b.com');

      await notifier.refreshProfile();

      expect(container.read(authCtrlProvider).value, isA<AuthAwaitingOtp>());
    });
  });

  group('updateProfile', () {
    test('updates profile when signed in', () async {
      final repo = FakeAuthRepository(
        updateProfileResult: kTestSecondaryUserProfile,
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = const AsyncData(AuthSignedIn(profile: kTestUserProfile));

      const request = UpdateProfileRequest(name: 'New Name');
      await notifier.updateProfile(request);

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthSignedIn>());
      expect((state as AuthSignedIn).profile.id, 'u2');
      expect(repo.lastUpdateRequest?.name, 'New Name');
    });

    test('throws AuthFailure with sessionRevoked when not signed in', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await expectLater(
        container
            .read(authCtrlProvider.notifier)
            .updateProfile(const UpdateProfileRequest(name: 'X')),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.code,
            'code',
            AuthFailureCode.sessionRevoked,
          ),
        ),
      );
    });

    test('throws AuthFailure when in OTP state', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      await notifier.sendOtp(email: 'a@b.com');

      await expectLater(
        notifier.updateProfile(const UpdateProfileRequest(name: 'X')),
        throwsA(isA<AuthFailure>()),
      );
    });
  });

  group('updateAvatar', () {
    test('updates avatar when signed in', () async {
      final repo = FakeAuthRepository(
        updateAvatarResult: kTestSecondaryUserProfile,
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = const AsyncData(AuthSignedIn(profile: kTestUserProfile));

      await notifier.updateAvatar(
        bytes: const [1, 2, 3],
        filename: 'pic.png',
        contentType: 'image/png',
      );

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthSignedIn>());
      expect((state as AuthSignedIn).profile.id, 'u2');
      expect(repo.lastAvatarBytes, [1, 2, 3]);
      expect(repo.lastAvatarFilename, 'pic.png');
      expect(repo.lastAvatarContentType, 'image/png');
    });

    test('throws AuthFailure with sessionRevoked when not signed in', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await expectLater(
        container
            .read(authCtrlProvider.notifier)
            .updateAvatar(bytes: const [1], filename: 'a.jpg'),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.code,
            'code',
            AuthFailureCode.sessionRevoked,
          ),
        ),
      );
    });

    test('passes null contentType when not provided', () async {
      final repo = FakeAuthRepository(
        updateAvatarResult: kTestSecondaryUserProfile,
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = const AsyncData(AuthSignedIn(profile: kTestUserProfile));

      await notifier.updateAvatar(bytes: const [9], filename: 'x.webp');

      expect(repo.lastAvatarContentType, isNull);
    });
  });

  group('syncLocaleToServerIfSignedIn', () {
    test('calls updateProfile with locale tag when signed in', () async {
      final repo = FakeAuthRepository(
        updateProfileResult: kTestSecondaryUserProfile,
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = const AsyncData(AuthSignedIn(profile: kTestUserProfile));

      await notifier.syncLocaleToServerIfSignedIn(const Locale('en', 'US'));

      expect(repo.lastUpdateRequest?.locale, 'en-US');
    });

    test('does nothing when not signed in', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container
          .read(authCtrlProvider.notifier)
          .syncLocaleToServerIfSignedIn(const Locale('fr'));

      expect(repo.lastUpdateRequest, isNull);
    });

    test('does nothing when locale is null', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = const AsyncData(AuthSignedIn(profile: kTestUserProfile));

      await notifier.syncLocaleToServerIfSignedIn(null);

      expect(repo.lastUpdateRequest, isNull);
    });
  });

  group('auth controller sign-out and persistence regressions', () {
    test('sendOtp transitions to AuthAwaitingOtp', () async {
      final fake = SignOutTrackingAuthRepository();
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container
          .read(authCtrlProvider.notifier)
          .sendOtp(email: 'user@example.com');

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthAwaitingOtp>());
      expect((state as AuthAwaitingOtp).email, 'user@example.com');
    });

    test('updateAvatar throws AuthFailure when not signed in', () async {
      final fake = SignOutTrackingAuthRepository();
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());

      await expectLater(
        container
            .read(authCtrlProvider.notifier)
            .updateAvatar(bytes: const [1, 2, 3], filename: 'a.jpg'),
        throwsA(isA<AuthFailure>()),
      );
    });

    test('signOut stays signed out when Google sign-out throws', () async {
      final fake = SignOutTrackingAuthRepository();
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(fake),
          googleSignInServiceProvider.overrideWithValue(
            ThrowingGoogleSignInService(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      container.read(authCtrlProvider.notifier).state = const AsyncData(
        AuthSignedIn(profile: kTestUserProfile),
      );

      await container.read(authCtrlProvider.notifier).signOut();

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
      expect(await fake.hasAccessToken(), isFalse);
    });

    test('handleAuthCallbackUri resets to AuthSignedOut and surfaces an '
        'AuthFailure when persisting tokens throws a non-AuthFailure error '
        '(e.g. a keychain PlatformException), instead of leaving the flow '
        'stuck on AuthSigningInWebPkce forever', () async {
      final fake = PersistFailsAuthRepository();
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      final pkce = generatePkcePair();
      const oauthState = 'state-123';
      notifier.state = AsyncData(
        AuthSigningInWebPkce(
          oauthState: oauthState,
          codeVerifier: pkce.verifier,
          redirectUri: 'enjoyplayer://auth/callback',
          startedAt: DateTime.now(),
        ),
      );

      await expectLater(
        notifier.handleAuthCallbackUri(
          Uri.parse('enjoyplayer://auth/callback?code=abc&state=$oauthState'),
        ),
        throwsA(isA<AuthFailure>()),
      );

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test(
      'signOut clears local session immediately and revokes in background',
      () async {
        final revokeGate = Completer<void>();
        final fake = SignOutTrackingAuthRepository()..revokeGate = revokeGate;
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(fake)],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        container.read(authCtrlProvider.notifier).state = const AsyncData(
          AuthSignedIn(profile: kTestUserProfile),
        );

        await container.read(authCtrlProvider.notifier).signOut();

        expect(fake.signOutCalls.sublist(0, 2), ['read', 'clear']);
        expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
        expect(fake.revokedTokens, ['refresh-token-1']);

        revokeGate.complete();
        await Future<void>.delayed(Duration.zero);
      },
    );

    test(
      'signOut calls the best-effort revoke once and clears the local session',
      () async {
        final fake = SignOutTrackingAuthRepository();
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(fake)],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        container.read(authCtrlProvider.notifier).state = const AsyncData(
          AuthSignedIn(profile: kTestUserProfile),
        );

        await container.read(authCtrlProvider.notifier).signOut();
        await Future<void>.delayed(Duration.zero);

        expect(fake.signOutCalls, ['read', 'clear', 'revoke']);
        expect(fake.revokedTokens, ['refresh-token-1']);
        expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
      },
    );
  });
}
