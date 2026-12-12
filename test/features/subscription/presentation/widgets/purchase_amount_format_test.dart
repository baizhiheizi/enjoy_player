import 'package:enjoy_player/features/subscription/presentation/widgets/purchase_amount_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

void main() {
  final previousDefault = Intl.defaultLocale;
  setUpAll(() => Intl.defaultLocale = 'en');
  tearDownAll(() => Intl.defaultLocale = previousDefault);

  group('normalizeCurrencyCode', () {
    test('defaults null or empty to USD and uppercases codes', () {
      expect(normalizeCurrencyCode(null), 'USD');
      expect(normalizeCurrencyCode(''), 'USD');
      expect(normalizeCurrencyCode('  '), 'USD');
      expect(normalizeCurrencyCode('sgd'), 'SGD');
      expect(normalizeCurrencyCode(' usd '), 'USD');
    });
  });

  group('formatCurrencyAmount', () {
    test('formats USD with dollar sign', () {
      expect(
        formatCurrencyAmount(12.5, currency: 'USD', locale: 'en'),
        r'$12.50',
      );
      expect(formatCurrencyAmount(0, locale: 'en'), r'$0.00');
      expect(
        formatCurrencyAmount(1234.5, currency: 'USD', locale: 'en'),
        r'$1,234.50',
      );
    });

    test('formats SGD unambiguously with S dollar symbol', () {
      expect(
        formatCurrencyAmount(12.99, currency: 'SGD', locale: 'en'),
        r'S$12.99',
      );
      expect(
        formatCurrencyAmount(126.99, currency: 'sgd', locale: 'en'),
        r'S$126.99',
      );
    });

    test('formats EUR and unknown ISO codes cleanly', () {
      expect(
        formatCurrencyAmount(9.99, currency: 'EUR', locale: 'en'),
        '€9.99',
      );
      expect(
        formatCurrencyAmount(15, currency: 'AUD', locale: 'en'),
        'AUD 15.00',
      );
    });
  });

  group('formatCurrencyAmountString', () {
    test('parses numeric strings and formats with currency', () {
      expect(
        formatCurrencyAmountString('6.99', currency: 'SGD', locale: 'en'),
        r'S$6.99',
      );
      expect(
        formatCurrencyAmountString('5.00', currency: null, locale: 'en'),
        r'$5.00',
      );
    });

    test('falls back to symbol prefix for non-numeric strings', () {
      expect(
        formatCurrencyAmountString('N/A', currency: 'SGD', locale: 'en'),
        r'S$N/A',
      );
    });
  });
}
