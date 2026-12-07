import 'package:currency_analytics/main.dart';
import 'package:currency_analytics/models/currency_models.dart';
import 'package:currency_analytics/services/cache_service.dart';
import 'package:currency_analytics/services/frankfurter_api.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('converter loads rates and validates the amount', (tester) async {
    await tester.pumpWidget(
      MyApp(
        api: _FakeFrankfurterApi(),
        cacheService: _FakeCacheService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Currency exchange'), findsOneWidget);
    expect(find.text('1.00 EUR = 1.08 USD'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('amount-field')), '0');
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a number greater than 0 and no more than 1 trillion.'),
      findsOneWidget,
    );

    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('7-day view'), findsOneWidget);
    await tester.tap(find.text('7-day view'));
    await tester.pumpAndSettle();
    expect(find.text('7-day statistics'), findsOneWidget);
  });
}

class _FakeFrankfurterApi extends FrankfurterApi {
  _FakeFrankfurterApi()
      : super(
          client: MockClient(
            (_) async => http.Response('{}', 200),
          ),
        );

  @override
  Future<double> getLatestRate(
      String baseCurrency, String targetCurrency) async {
    return 1.08;
  }

  @override
  Future<List<ExchangeRatePoint>> getHistoricalRates(
    String baseCurrency,
    String targetCurrency, {
    required int days,
    DateTime? endDate,
  }) async {
    final end = endDate ?? DateTime.now();
    return [
      for (var day = days; day > 0; day--)
        ExchangeRatePoint(
          date: end.subtract(Duration(days: day)),
          rate: 1.07 + (days - day) * 0.001,
        ),
    ];
  }
}

class _FakeCacheService extends CacheService {
  @override
  Future<void> save(CachedCurrencyData data) async {}

  @override
  Future<CachedCurrencyData?> load(
    String baseCurrency,
    String targetCurrency,
  ) async {
    return null;
  }
}
