import 'package:enjoy_player/features/auth/application/account_session_provider.dart';

class CheckoutAccount extends AccountSessionCtrl {
  @override
  AccountSession build() => AccountSession('A');

  void switchTo(String id) => state = state.transition(id);
}
