import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/routing/auth_redirect.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';

void main() {
  test(
    'pronunciation route path requires sign-in and round-trips through from',
    () {
      expect(kPronunciationRoutePath, '/pronunciation');
      expect(
        resolveAuthRedirect(
          matchedLocation: kPronunciationRoutePath,
          auth: const AsyncData(AuthSignedOut()),
        ),
        '/sign-in?from=%2Fpronunciation',
      );
      expect(
        resolvePostSignInPath(encodeSignInFrom(kPronunciationRoutePath)),
        kPronunciationRoutePath,
      );
      expect(
        resolveAuthRedirect(
          matchedLocation: kPronunciationRoutePath,
          auth: const AsyncData(
            AuthSignedIn(
              profile: UserProfile(id: 'u1', email: 'a@b.com', name: 'A'),
            ),
          ),
        ),
        isNull,
      );
    },
  );

  test(
    'pronunciation route is registered as a secondary route, not primary nav',
    () {
      final routesSource = File(
        'lib/core/routing/app_router_routes.dart',
      ).readAsStringSync();
      final primaryStart = routesSource.indexOf(
        'List<RouteBase> _primaryShellRoutes()',
      );
      final playerStart = routesSource.indexOf(
        'List<RouteBase> _playerRoutes()',
      );
      final profileStart = routesSource.indexOf(
        'List<RouteBase> _profileRoutes()',
      );

      final primaryBlock = routesSource.substring(primaryStart, playerStart);
      final profileBlock = routesSource.substring(profileStart);

      expect(primaryBlock, isNot(contains('kPronunciationRoutePath')));
      expect(primaryBlock, isNot(contains('/pronunciation')));
      expect(profileBlock, contains('kPronunciationRoutePath'));
      expect(profileBlock, contains('PronunciationCheckupScreen'));
    },
  );
}
