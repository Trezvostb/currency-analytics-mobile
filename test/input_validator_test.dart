import 'package:currency_analytics/services/input_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InputValidator.isValidAmount', () {
    test('accepts integers, decimals, large values, and surrounding spaces',
        () {
      for (final amount in [
        '1',
        '42',
        '0.01',
        '123.456',
        '999999999999',
        '1000000000000',
        '  12.5  ',
      ]) {
        expect(
          InputValidator.isValidAmount(amount),
          isTrue,
          reason: 'Expected "$amount" to be valid.',
        );
      }
    });

    test('rejects empty, non-positive, non-numeric, and out-of-range values',
        () {
      for (final amount in [
        '',
        '   ',
        '0',
        '-1',
        '-0.01',
        'not a number',
        'NaN',
        'Infinity',
        '-Infinity',
        '1000000000001',
      ]) {
        expect(
          InputValidator.isValidAmount(amount),
          isFalse,
          reason: 'Expected "$amount" to be invalid.',
        );
      }
    });
  });

  group('InputValidator.isValidCurrencyCode', () {
    test('accepts exactly three uppercase letters', () {
      for (final code in ['USD', 'EUR', 'GBP']) {
        expect(
          InputValidator.isValidCurrencyCode(code),
          isTrue,
          reason: 'Expected "$code" to be valid.',
        );
      }
    });

    test('rejects lowercase, wrong-length, whitespace, and non-letter codes',
        () {
      for (final code in [
        '',
        'US',
        'USDD',
        'usd',
        'Usd',
        'U D',
        'U1D',
      ]) {
        expect(
          InputValidator.isValidCurrencyCode(code),
          isFalse,
          reason: 'Expected "$code" to be invalid.',
        );
      }
    });
  });
}
