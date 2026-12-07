import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/currency_models.dart';

class CacheService {
  CacheService({SharedPreferences? preferences}) : _preferences = preferences;

  final SharedPreferences? _preferences;

  Future<void> save(CachedCurrencyData data) async {
    final preferences = await _getPreferences();
    await preferences.setString(
      _cacheKey(data.baseCurrency, data.targetCurrency),
      jsonEncode(data.toJson()),
    );
  }

  Future<CachedCurrencyData?> load(
    String baseCurrency,
    String targetCurrency,
  ) async {
    final preferences = await _getPreferences();
    final json = preferences.getString(
      _cacheKey(baseCurrency, targetCurrency),
    );
    if (json == null) {
      return null;
    }

    final decoded = jsonDecode(json);
    if (decoded is! Map) {
      throw const FormatException('Cached currency data must be an object.');
    }

    try {
      return CachedCurrencyData.fromJson(Map<String, dynamic>.from(decoded));
    } on TypeError {
      throw const FormatException(
        'Cached currency data contains invalid field types.',
      );
    }
  }

  Future<SharedPreferences> _getPreferences() async {
    final preferences = _preferences;
    if (preferences != null) {
      return preferences;
    }
    return SharedPreferences.getInstance();
  }

  String _cacheKey(String baseCurrency, String targetCurrency) {
    return '${baseCurrency}_$targetCurrency';
  }
}
