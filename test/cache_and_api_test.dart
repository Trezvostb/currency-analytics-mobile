import 'dart:convert';

import 'package:currency_analytics/models/currency_models.dart';
import 'package:currency_analytics/services/cache_service.dart';
import 'package:currency_analytics/services/frankfurter_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('CachedCurrencyData serialization', () {
    test('round-trips both histories and the fetched timestamp', () {
      final data = _sampleData();
      final restored = CachedCurrencyData.fromJson(data.toJson());

      expect(restored.baseCurrency, data.baseCurrency);
      expect(restored.targetCurrency, data.targetCurrency);
      expect(restored.currentRate, data.currentRate);
      expect(restored.fetchedAt, data.fetchedAt);
      _expectPointsEqual(restored.history7Days, data.history7Days);
      _expectPointsEqual(restored.history30Days, data.history30Days);
    });
  });

  group('CacheService', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('persists data and isolates different currency pairs', () async {
      final preferences = await SharedPreferences.getInstance();
      final cache = CacheService(preferences: preferences);
      final eurUsd = _sampleData();
      final gbpJpy = CachedCurrencyData(
        baseCurrency: 'GBP',
        targetCurrency: 'JPY',
        currentRate: 188.25,
        history7Days: [ExchangeRatePoint(date: _date(2), rate: 187.5)],
        history30Days: [ExchangeRatePoint(date: _date(3), rate: 188.25)],
        fetchedAt: _date(4),
      );

      await cache.save(eurUsd);
      await cache.save(gbpJpy);

      final loadedEurUsd = await cache.load('EUR', 'USD');
      final loadedGbpJpy = await cache.load('GBP', 'JPY');
      expect(loadedEurUsd, isNotNull);
      expect(loadedEurUsd!.currentRate, eurUsd.currentRate);
      expect(loadedEurUsd.fetchedAt, eurUsd.fetchedAt);
      _expectPointsEqual(loadedEurUsd.history30Days, eurUsd.history30Days);
      expect(loadedGbpJpy, isNotNull);
      expect(loadedGbpJpy!.currentRate, gbpJpy.currentRate);
      expect(await cache.load('EUR', 'JPY'), isNull);
      expect(await cache.load('USD', 'EUR'), isNull);
    });
  });

  group('FrankfurterApi', () {
    test('parses the latest exchange rate', () async {
      final api = _apiReturning(
        http.Response(
            jsonEncode({
              'rates': {'USD': 1.08}
            }),
            200),
      );

      expect(await api.getLatestRate('EUR', 'USD'), 1.08);
    });

    test('parses and sorts historical rates chronologically', () async {
      final api = _apiReturning(
        http.Response(
          jsonEncode({
            'rates': {
              '2024-01-03': {'USD': 1.1},
              '2024-01-01': {'USD': 1.0},
              '2024-01-02': {'USD': 1.05},
            },
          }),
          200,
        ),
      );

      final points = await api.getHistoricalRates(
        'EUR',
        'USD',
        days: 7,
        endDate: DateTime.utc(2024, 1, 3),
      );

      expect(points.map((point) => point.date.day).toList(), [1, 2, 3]);
      expect(points.map((point) => point.rate).toList(), [1.0, 1.05, 1.1]);
    });

    test('throws a typed exception for non-success HTTP responses', () async {
      final api = _apiReturning(http.Response('Unavailable', 503));

      await expectLater(
        api.getLatestRate('EUR', 'USD'),
        throwsA(
          isA<FrankfurterHttpException>().having(
            (error) => error.statusCode,
            'statusCode',
            503,
          ),
        ),
      );
    });

    test('throws a typed exception for malformed JSON', () async {
      final api = _apiReturning(http.Response('{invalid json', 200));

      await expectLater(
        api.getLatestRate('EUR', 'USD'),
        throwsA(isA<FrankfurterMalformedResponseException>()),
      );
    });

    test('throws a typed exception when the rates map is empty', () async {
      final api = _apiReturning(
        http.Response(jsonEncode({'rates': <String, double>{}}), 200),
      );

      await expectLater(
        api.getLatestRate('EUR', 'USD'),
        throwsA(isA<FrankfurterEmptyRatesException>()),
      );
    });
  });
}

FrankfurterApi _apiReturning(http.Response response) {
  return FrankfurterApi(
    client: MockClient((_) async => response),
  );
}

CachedCurrencyData _sampleData() {
  return CachedCurrencyData(
    baseCurrency: 'EUR',
    targetCurrency: 'USD',
    currentRate: 1.08,
    history7Days: [
      ExchangeRatePoint(date: _date(1), rate: 1.07),
      ExchangeRatePoint(date: _date(2), rate: 1.08),
    ],
    history30Days: [
      ExchangeRatePoint(date: _date(3), rate: 1.05),
      ExchangeRatePoint(date: _date(4), rate: 1.08),
    ],
    fetchedAt: _date(5),
  );
}

DateTime _date(int day) => DateTime.utc(2024, 2, day);

void _expectPointsEqual(
  List<ExchangeRatePoint> actual,
  List<ExchangeRatePoint> expected,
) {
  expect(actual, hasLength(expected.length));
  for (var index = 0; index < expected.length; index++) {
    expect(actual[index].date, expected[index].date);
    expect(actual[index].rate, expected[index].rate);
  }
}
