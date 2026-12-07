import '../models/currency_models.dart';

class StatisticsCalculator {
  static PeriodStatistics calculate(List<ExchangeRatePoint> points) {
    if (points.isEmpty) {
      return const PeriodStatistics(
        min: 0,
        max: 0,
        average: 0,
        absoluteChange: 0,
        percentChange: 0,
        trend: TrendDirection.unchanged,
      );
    }

    var min = points.first.rate;
    var max = points.first.rate;
    var sum = 0.0;

    for (final point in points) {
      if (point.rate < min) min = point.rate;
      if (point.rate > max) max = point.rate;
      sum += point.rate;
    }

    final first = points.first.rate;
    final last = points.last.rate;
    final absoluteChange = last - first;
    final percentChange = first == 0 ? 0.0 : absoluteChange / first * 100;
    final trend = absoluteChange > 0
        ? TrendDirection.growth
        : absoluteChange < 0
            ? TrendDirection.decline
            : TrendDirection.unchanged;

    return PeriodStatistics(
      min: min,
      max: max,
      average: sum / points.length,
      absoluteChange: absoluteChange,
      percentChange: percentChange,
      trend: trend,
    );
  }
}
