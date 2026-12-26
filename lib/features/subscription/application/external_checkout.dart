import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/utils/launch_pay_url.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';

typedef CheckoutLink<T> = ({T result, String? url, void Function() register});

Future<T?> runExternalCheckout<T>(
  Ref ref,
  void Function(AsyncValue<void>) publish,
  Future<CheckoutLink<T>?> Function(bool Function() current) start,
) async {
  final account = ref.read(accountSessionCtrlProvider);
  bool current() => ref.mounted && account.isCurrent;
  if (account.userId == null) return null;
  publish(const AsyncLoading());
  try {
    final link = await start(current);
    if (!current()) return null;
    if (link == null) {
      publish(const AsyncData(null));
      return null;
    }
    await launchPayUrl(link.url);
    if (!current()) return null;
    link.register();
    publish(const AsyncData(null));
    return link.result;
  } catch (error, stack) {
    if (!current()) return null;
    publish(AsyncError(error, stack));
    rethrow;
  }
}
