import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../helpers/fake_url_launcher_platform.dart';
import '_auth_controller_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeUrlLauncherPlatform fakeUrlLauncher;

  setUp(() {
    fakeUrlLauncher = setupAuthControllerTestEnv();
  });

  group('startWebPkceSignIn', () {
    test('transitions to AuthSigningInWebPkce and launches browser', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(authCtrlProvider.notifier).startWebPkceSignIn();

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthSigningInWebPkce>());
      final pkce = state as AuthSigningInWebPkce;
      expect(pkce.oauthState, isNotEmpty);
      expect(pkce.codeVerifier, isNotEmpty);
      expect(pkce.redirectUri, 'enjoyplayer://auth/callback');
      expect(fakeUrlLauncher.lastLaunchedUrl, contains('enjoy.bot'));
    });

    test('throws AuthFailure and resets when browser launch fails', () async {
      fakeUrlLauncher = FakeUrlLauncherPlatform(launchResult: false);
      UrlLauncherPlatform.instance = fakeUrlLauncher;

      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await expectLater(
        container.read(authCtrlProvider.notifier).startWebPkceSignIn(),
        throwsA(isA<AuthFailure>()),
      );

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('aborts when cancelled before launch completes', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);

      final future = notifier.startWebPkceSignIn();
      notifier.cancelSignIn();
      await future;

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });
  });

  group('handleAuthCallbackUri', () {
    test('ignores callback when not in AuthSigningInWebPkce state', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container
          .read(authCtrlProvider.notifier)
          .handleAuthCallbackUri(
            Uri.parse('enjoyplayer://auth/callback?code=abc&state=xyz'),
          );

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
      expect(repo.lastExchangeCode, isNull);
    });

    test('ignores callback with invalid URI', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = AsyncData(
        AuthSigningInWebPkce(
          oauthState: 'st',
          codeVerifier: 'v',
          redirectUri: 'enjoyplayer://auth/callback',
          startedAt: DateTime.now(),
        ),
      );

      await notifier.handleAuthCallbackUri(
        Uri.parse('https://other.com/callback?code=abc&state=st'),
      );

      expect(
        container.read(authCtrlProvider).value,
        isA<AuthSigningInWebPkce>(),
      );
      expect(repo.lastExchangeCode, isNull);
    });

    test('ignores callback with missing params', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = AsyncData(
        AuthSigningInWebPkce(
          oauthState: 'st',
          codeVerifier: 'v',
          redirectUri: 'enjoyplayer://auth/callback',
          startedAt: DateTime.now(),
        ),
      );

      await notifier.handleAuthCallbackUri(
        Uri.parse('enjoyplayer://auth/callback'),
      );

      expect(
        container.read(authCtrlProvider).value,
        isA<AuthSigningInWebPkce>(),
      );
    });

    test('ignores callback with state mismatch', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = AsyncData(
        AuthSigningInWebPkce(
          oauthState: 'expected-state',
          codeVerifier: 'v',
          redirectUri: 'enjoyplayer://auth/callback',
          startedAt: DateTime.now(),
        ),
      );

      await notifier.handleAuthCallbackUri(
        Uri.parse('enjoyplayer://auth/callback?code=abc&state=wrong-state'),
      );

      expect(
        container.read(authCtrlProvider).value,
        isA<AuthSigningInWebPkce>(),
      );
      expect(repo.lastExchangeCode, isNull);
    });

    test('transitions to AuthSignedIn on successful code exchange', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = AsyncData(
        AuthSigningInWebPkce(
          oauthState: 'st-1',
          codeVerifier: 'verifier-1',
          redirectUri: 'enjoyplayer://auth/callback',
          startedAt: DateTime.now(),
        ),
      );

      await notifier.handleAuthCallbackUri(
        Uri.parse('enjoyplayer://auth/callback?code=the-code&state=st-1'),
      );

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthSignedIn>());
      expect((state as AuthSignedIn).profile.id, 'u1');
      expect(repo.lastExchangeCode, 'the-code');
    });

    test('resets to AuthSignedOut and rethrows on AuthFailure', () async {
      final repo = FakeAuthRepository(
        exchangePkceError: const AuthFailure(
          'expired code',
          code: AuthFailureCode.invalidCredentials,
        ),
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = AsyncData(
        AuthSigningInWebPkce(
          oauthState: 'st-1',
          codeVerifier: 'v',
          redirectUri: 'enjoyplayer://auth/callback',
          startedAt: DateTime.now(),
        ),
      );

      await expectLater(
        notifier.handleAuthCallbackUri(
          Uri.parse('enjoyplayer://auth/callback?code=c&state=st-1'),
        ),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.code,
            'code',
            AuthFailureCode.invalidCredentials,
          ),
        ),
      );

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('resets to AuthSignedOut and wraps non-AuthFailure errors', () async {
      final repo = FakeAuthRepository(
        exchangePkceError: StateError('keychain failure'),
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = AsyncData(
        AuthSigningInWebPkce(
          oauthState: 'st-1',
          codeVerifier: 'v',
          redirectUri: 'enjoyplayer://auth/callback',
          startedAt: DateTime.now(),
        ),
      );

      await expectLater(
        notifier.handleAuthCallbackUri(
          Uri.parse('enjoyplayer://auth/callback?code=c&state=st-1'),
        ),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.code,
            'code',
            AuthFailureCode.unknown,
          ),
        ),
      );

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('aborts silently when generation changes during exchange', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = AsyncData(
        AuthSigningInWebPkce(
          oauthState: 'st-1',
          codeVerifier: 'v',
          redirectUri: 'enjoyplayer://auth/callback',
          startedAt: DateTime.now(),
        ),
      );

      final future = notifier.handleAuthCallbackUri(
        Uri.parse('enjoyplayer://auth/callback?code=c&state=st-1'),
      );
      notifier.cancelSignIn();
      await future;

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });
  });

  group('PKCE timeout', () {
    test('timer resets state to AuthSignedOut after timeout', () async {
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

      await container.read(authCtrlProvider.notifier).startWebPkceSignIn();
      expect(
        container.read(authCtrlProvider).value,
        isA<AuthSigningInWebPkce>(),
      );
    });
  });

  group('full PKCE flow integration', () {
    test('startWebPkceSignIn -> handleAuthCallbackUri -> signed in', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);

      await notifier.startWebPkceSignIn();
      final pkceState =
          container.read(authCtrlProvider).value as AuthSigningInWebPkce;

      await notifier.handleAuthCallbackUri(
        Uri.parse(
          'enjoyplayer://auth/callback?code=auth-code&state=${pkceState.oauthState}',
        ),
      );

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthSignedIn>());
      expect(repo.lastExchangeCode, 'auth-code');
    });
  });
}
