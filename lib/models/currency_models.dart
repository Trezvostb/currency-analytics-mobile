class ExchangeRatePoint {
  const ExchangeRatePoint({
    required this.date,
    required this.rate,
  });

  final DateTime date;
  final double rate;
}

enum TrendDirection {
  growth,
  decline,
  unchanged,
}

class PeriodStatistics {
  const PeriodStatistics({
    required this.min,
    required this.max,
    required this.average,
    required this.absoluteChange,
    required this.percentChange,
    required this.trend,
  });

  final double min;
  final double max;
  final double average;
  final double absoluteChange;
  final double percentChange;
  final TrendDirection trend;
}

class CachedCurrencyData {
  const CachedCurrencyData({
    required this.baseCurrency,
    required this.targetCurrency,
    required this.currentRate,
    required this.history7Days,
    required this.history30Days,
    required this.fetchedAt,
  });

  final String baseCurrency;
  final String targetCurrency;
  final double currentRate;
  final List<ExchangeRatePoint> history7Days;
  final List<ExchangeRatePoint> history30Days;
  final DateTime fetchedAt;

  Map<String, dynamic> toJson() => {
        'baseCurrency': baseCurrency,
        'targetCurrency': targetCurrency,
        'currentRate': currentRate,
        'history7Days': history7Days.map(_pointToJson).toList(),
        'history30Days': history30Days.map(_pointToJson).toList(),
        'fetchedAt': fetchedAt.toIso8601String(),
      };

  factory CachedCurrencyData.fromJson(Map<String, dynamic> json) {
    return CachedCurrencyData(
      baseCurrency: _requiredString(json, 'baseCurrency'),
      targetCurrency: _requiredString(json, 'targetCurrency'),
      currentRate: _requiredDouble(json, 'currentRate'),
      history7Days: _parseHistory(json, 'history7Days'),
      history30Days: _parseHistory(json, 'history30Days'),
      fetchedAt: _requiredDateTime(json, 'fetchedAt'),
    );
  }

  static Map<String, dynamic> _pointToJson(ExchangeRatePoint point) => {
        'date': point.date.toIso8601String(),
        'rate': point.rate,
      };

  static List<ExchangeRatePoint> _parseHistory(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];
    if (value is! List) {
      throw FormatException('Expected "$key" to be a list.');
    }

    return value.map((item) {
      if (item is! Map) {
        throw FormatException('Expected each "$key" item to be an object.');
      }

      final point = Map<String, dynamic>.from(item);
      return ExchangeRatePoint(
        date: _requiredDateTime(point, 'date'),
        rate: _requiredDouble(point, 'rate'),
      );
    }).toList();
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Expected "$key" to be a string.');
    }
    return value;
  }

  static double _requiredDouble(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! num || !value.toDouble().isFinite) {
      throw FormatException('Expected "$key" to be a finite number.');
    }
    return value.toDouble();
  }

  static DateTime _requiredDateTime(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Expected "$key" to be a date string.');
    }

    try {
      return DateTime.parse(value);
    } on FormatException {
      throw FormatException('Expected "$key" to be a valid date string.');
    }
  }
}
