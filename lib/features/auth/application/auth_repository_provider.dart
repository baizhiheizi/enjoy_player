/// Riverpod provider wiring for [AuthRepository] and 401 refresh hook.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/api/secure_token_store.dart';
import 'package:enjoy_player/data/api/services/auth_api.dart';
import 'package:enjoy_player/data/api/services/direct_uploads_api.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/data/auth_repository.dart';

part 'auth_repository_provider.g.dart';

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) {
  final userClient = ref.watch(apiClientProvider);
  final repo = AuthRepository(
    authApi: AuthApi(
      authClient: ref.watch(authApiClientProvider),
      userClient: userClient,
    ),
    directUploadsApi: DirectUploadsApi(userClient),
    tokenStore: ref.watch(secureTokenStoreProvider),
    getBaseUrl: () => ref.read(apiBaseUrlProvider.future),
    onSessionLost: () => ref.invalidate(authCtrlProvider),
  );

  final refresher = ref.read(apiTokenRefresherProvider);
  Future<bool> onRefresh() async {
    final ok = await repo.refreshSession();
    if (!ok) {
      final hasToken = await repo.hasAccessToken();
      if (!hasToken) {
        ref.invalidate(authCtrlProvider);
      }
    }
    return ok;
  }

  refresher.register(
    onRefresh,
    getSessionGeneration: () => repo.sessionGeneration,
  );
  ref.onDispose(() => refresher.clear(onRefresh));

  return repo;
}
