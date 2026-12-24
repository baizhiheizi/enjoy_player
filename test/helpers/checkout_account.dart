import 'package:enjoy_player/features/auth/application/auth_controller.dart';

class CheckoutAccount extends AccountSessionCtrl {
  @override
  AccountSession build() => AccountSession('A');

  void switchTo(String id) => state = state.transition(id);
}
