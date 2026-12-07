class InputValidator {
  static const double maximumAmount = 1e12;
  static final RegExp _currencyCodePattern = RegExp(r'^[A-Z]{3}$');

  static bool isValidAmount(String input) {
    final value = double.tryParse(input.trim());
    return value != null &&
        value.isFinite &&
        value > 0 &&
        value <= maximumAmount;
  }

  static bool isValidCurrencyCode(String code) {
    return _currencyCodePattern.hasMatch(code);
  }
}
