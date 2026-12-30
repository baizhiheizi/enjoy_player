import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fixtures/test_api_client.dart';
import '_auth_controller_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(setupAuthControllerTestEnv);

  group('sendOtp', () {
    test('transitions to AuthAwaitingOtp with trimmed email', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container
          .read(authCtrlProvider.notifier)
          .sendOtp(email: '  user@example.com  ');

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthAwaitingOtp>());
      final otp = state as AuthAwaitingOtp;
      expect(otp.email, 'user@example.com');
      expect(otp.requestId, 'req-1');
      expect(otp.resendAfterSeconds, 30);
    });

    test('aborts when cancelled during sendOtp delay', () async {
      final repo = FakeAuthRepository(
        sendOtpDelay: const Duration(milliseconds: 100),
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);

      final future = notifier.sendOtp(email: 'a@b.com');
      notifier.cancelSignIn();
      await future;

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });
  });

  group('verifyOtp', () {
    test('transitions to AuthSignedIn on success', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      await notifier.sendOtp(email: 'user@example.com');
      await notifier.verifyOtp(code: '123456');

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthSignedIn>());
      expect((state as AuthSignedIn).profile.id, 'u1');
      expect(repo.lastVerifyCode, '123456');
    });

    test('throws AuthFailure when not in AuthAwaitingOtp state', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await expectLater(
        container.read(authCtrlProvider.notifier).verifyOtp(code: '123'),
        throwsA(isA<AuthFailure>()),
      );
    });

    test('throws AuthFailure when signed in (not awaiting OTP)', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      notifier.state = const AsyncData(AuthSignedIn(profile: kTestUserProfile));

      await expectLater(
        notifier.verifyOtp(code: '123'),
        throwsA(isA<AuthFailure>()),
      );
    });

    test('propagates repository error', () async {
      final repo = FakeAuthRepository(
        verifyOtpError: const AuthFailure(
          'Invalid code',
          code: AuthFailureCode.invalidCredentials,
        ),
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      await notifier.sendOtp(email: 'user@example.com');

      await expectLater(
        notifier.verifyOtp(code: '000000'),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.code,
            'code',
            AuthFailureCode.invalidCredentials,
          ),
        ),
      );
    });

    test('aborts when cancelled mid-flight', () async {
      final repo = FakeAuthRepository(
        sendOtpDelay: const Duration(milliseconds: 50),
      );
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      await notifier.sendOtp(email: 'user@example.com');

      final future = notifier.verifyOtp(code: '123456');
      notifier.cancelSignIn();
      await future;

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });
  });

  group('resendOtp', () {
    test('re-sends OTP when in AuthAwaitingOtp state', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);
      await notifier.sendOtp(email: 'user@example.com');
      await notifier.resendOtp();

      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthAwaitingOtp>());
      expect((state as AuthAwaitingOtp).email, 'user@example.com');
      expect(repo.lastOtpEmail, 'user@example.com');
    });

    test('does nothing when not in AuthAwaitingOtp state', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(authCtrlProvider.notifier).resendOtp();

      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
      expect(repo.lastOtpEmail, isNull);
    });
  });

  group('full OTP flow integration', () {
    test('sendOtp -> verifyOtp -> signed in', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);

      await notifier.sendOtp(email: 'test@enjoy.bot');
      expect(container.read(authCtrlProvider).value, isA<AuthAwaitingOtp>());

      await notifier.verifyOtp(code: '654321');
      final state = container.read(authCtrlProvider).value;
      expect(state, isA<AuthSignedIn>());
      expect((state as AuthSignedIn).profile.email, 'user@example.com');
    });

    test('sendOtp -> cancelSignIn -> verifyOtp throws', () async {
      final repo = FakeAuthRepository();
      final container = authTestContainer(repo: repo);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(authCtrlProvider.notifier);

      await notifier.sendOtp(email: 'test@enjoy.bot');
      notifier.cancelSignIn();

      await expectLater(
        notifier.verifyOtp(code: '123'),
        throwsA(isA<AuthFailure>()),
      );
    });
  });
}
