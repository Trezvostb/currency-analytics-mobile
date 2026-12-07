import 'package:currency_analytics/models/currency_models.dart';
import 'package:currency_analytics/services/statistics_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final date = DateTime.utc(2024, 1, 1);

  ExchangeRatePoint point(double rate, [int day = 0]) {
    return ExchangeRatePoint(
      date: date.add(Duration(days: day)),
      rate: rate,
    );
  }

  group('StatisticsCalculator.calculate', () {
    test('returns finite zero defaults for an empty list', () {
      final statistics = StatisticsCalculator.calculate([]);

      expect(statistics.min, 0);
      expect(statistics.max, 0);
      expect(statistics.average, 0);
      expect(statistics.absoluteChange, 0);
      expect(statistics.percentChange, 0);
      expect(statistics.trend, TrendDirection.unchanged);
      expect(statistics.average.isFinite, isTrue);
      expect(statistics.percentChange.isFinite, isTrue);
    });

    test('handles a single point with no change', () {
      final statistics = StatisticsCalculator.calculate([point(1.25)]);

      expect(statistics.min, 1.25);
      expect(statistics.max, 1.25);
      expect(statistics.average, 1.25);
      expect(statistics.absoluteChange, 0);
      expect(statistics.percentChange, 0);
      expect(statistics.trend, TrendDirection.unchanged);
    });

    test('calculates exact range, average, and positive change for growth', () {
      final statistics = StatisticsCalculator.calculate([
        point(1.2),
        point(1.5, 1),
        point(1.8, 2),
      ]);

      expect(statistics.min, closeTo(1.2, 1e-12));
      expect(statistics.max, closeTo(1.8, 1e-12));
      expect(statistics.average, closeTo(1.5, 1e-12));
      expect(statistics.absoluteChange, closeTo(0.6, 1e-12));
      expect(statistics.percentChange, closeTo(50, 1e-12));
      expect(statistics.trend, TrendDirection.growth);
    });

    test('calculates negative change for decline', () {
      final statistics = StatisticsCalculator.calculate([
        point(1.8),
        point(1.5, 1),
        point(1.2, 2),
      ]);

      expect(statistics.min, closeTo(1.2, 1e-12));
      expect(statistics.max, closeTo(1.8, 1e-12));
      expect(statistics.average, closeTo(1.5, 1e-12));
      expect(statistics.absoluteChange, closeTo(-0.6, 1e-12));
      expect(statistics.percentChange, closeTo(-100 / 3, 1e-12));
      expect(statistics.trend, TrendDirection.decline);
    });

    test('returns unchanged trend when first and last rates match', () {
      final statistics = StatisticsCalculator.calculate([
        point(2),
        point(3, 1),
        point(2, 2),
      ]);

      expect(statistics.min, 2);
      expect(statistics.max, 3);
      expect(statistics.average, closeTo(7 / 3, 1e-12));
      expect(statistics.absoluteChange, 0);
      expect(statistics.percentChange, 0);
      expect(statistics.trend, TrendDirection.unchanged);
    });
  });
}
