/// Composition hooks allowing subscription flows to refresh or poll credits
/// without importing the `credits` feature directly.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Narrow wallet callbacks wired at app startup in `app_composition_overrides.dart`.
typedef CreditsWalletHook = ({
  void Function() invalidateSummary,
  Future<int> Function() fetchPermanentAvailable,
  void Function() invalidatePackages,
});

/// Optional credits-wallet hook; `null` when credits are not wired in scope.
final creditsWalletHookProvider = Provider<CreditsWalletHook?>((ref) => null);
