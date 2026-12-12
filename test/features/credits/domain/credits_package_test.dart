import 'package:enjoy_player/features/credits/domain/credits_package.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CreditsPackage.fromJson', () {
    final pkg = CreditsPackage.fromJson({
      'id': 'credits_standard',
      'amount': '19.99',
      'currency': 'sgd',
      'credits': 2200000,
      'name': 'Standard',
      'bonusPercent': 15,
      'recommended': true,
      'rate': {'usd': 1, 'credits': 100000},
    });
    expect(pkg.id, 'credits_standard');
    expect(pkg.credits, 2200000);
    expect(pkg.amount, '19.99');
    expect(pkg.currency, 'SGD');
    expect(pkg.name, 'Standard');
    expect(pkg.bonusPercent, 15);
    expect(pkg.recommended, isTrue);
  });

  test('CreditsPackage.fromJson defaults missing currency to USD', () {
    final pkg = CreditsPackage.fromJson({
      'id': 'credits_5',
      'amount': '5.00',
      'credits': 500000,
    });
    expect(pkg.currency, 'USD');
    expect(pkg.name, isNull);
    expect(pkg.bonusPercent, isNull);
    expect(pkg.recommended, isFalse);
  });

  test('CreditsPackagePurchaseSession.fromJson', () {
    final session = CreditsPackagePurchaseSession.fromJson({
      'id': 'pay-1',
      'status': 'pending',
      'paymentType': 'credits_package',
      'amount': '5.00',
      'payUrl': 'https://checkout.example.com',
      'package': {
        'id': 'credits_5',
        'amount': '5.00',
        'currency': 'USD',
        'credits': 500000,
      },
    });
    expect(session.payUrl, isNotEmpty);
    expect(session.package.credits, 500000);
  });
}
