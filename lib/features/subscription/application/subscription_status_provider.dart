/// Fetches live subscription status from Enjoy API.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/subscription/data/subscription_repository.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';

part 'subscription_status_provider.g.dart';

@Riverpod(keepAlive: true)
Future<SubscriptionStatus> subscriptionStatus(Ref ref) async {
  ref.listen<AsyncValue<AuthState>>(authCtrlProvider, (prev, next) {
    String? idOf(AsyncValue<AuthState>? v) => switch (v?.value) {
      AuthSignedIn(:final profile) => profile.id,
      _ => null,
    };
    if (idOf(prev) != idOf(next)) {
      ref.invalidateSelf();
    }
  });
  final repo = ref.watch(subscriptionRepositoryProvider);
  return repo.getStatus();
}
