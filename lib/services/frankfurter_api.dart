import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/currency_models.dart';

abstract class FrankfurterApiException implements Exception {
  const FrankfurterApiException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

class FrankfurterTimeoutException extends FrankfurterApiException {
  const FrankfurterTimeoutException() : super('The request timed out.');
}

class FrankfurterNetworkException extends FrankfurterApiException {
  const FrankfurterNetworkException(String message) : super(message);
}

class FrankfurterHttpException extends FrankfurterApiException {
  const FrankfurterHttpException({
    required this.statusCode,
    required String responseBody,
  }) : super('Request failed with HTTP status $statusCode: $responseBody');

  final int statusCode;
}

class FrankfurterEmptyRatesException extends FrankfurterApiException {
  const FrankfurterEmptyRatesException()
      : super('The response contains no exchange rates.');
}

class FrankfurterMalformedResponseException extends FrankfurterApiException {
  const FrankfurterMalformedResponseException(String message) : super(message);
}

class FrankfurterApi {
  FrankfurterApi({
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  Future<double> getLatestRate(
    String baseCurrency,
    String targetCurrency,
  ) async {
    final response = await _getJson(
      Uri.https('api.frankfurter.app', '/latest', {
        'from': baseCurrency,
        'to': targetCurrency,
      }),
    );
    final rates = _readRates(response);
    if (rates.isEmpty) {
      throw const FrankfurterEmptyRatesException();
    }

    return _readRate(rates[targetCurrency], targetCurrency);
  }

  Future<List<ExchangeRatePoint>> getHistoricalRates(
    String baseCurrency,
    String targetCurrency, {
    required int days,
    DateTime? endDate,
  }) async {
    if (days != 7 && days != 30) {
      throw ArgumentError.value(days, 'days', 'Must be 7 or 30.');
    }

    final end = endDate ?? DateTime.now();
    final start = end.subtract(Duration(days: days));
    final dateRange = '${_formatDate(start)}..${_formatDate(end)}';
    final response = await _getJson(
      Uri.https('api.frankfurter.app', '/$dateRange', {
        'from': baseCurrency,
        'to': targetCurrency,
      }),
    );
    final ratesByDate = _readRates(response);
    if (ratesByDate.isEmpty) {
      throw const FrankfurterEmptyRatesException();
    }

    final points = <ExchangeRatePoint>[];
    for (final entry in ratesByDate.entries) {
      final date = DateTime.tryParse(entry.key);
      if (date == null) {
        throw FrankfurterMalformedResponseException(
          'Invalid rate date "${entry.key}".',
        );
      }

      final rates = _readRates(entry.value);
      points.add(
        ExchangeRatePoint(
          date: date,
          rate: _readRate(rates[targetCurrency], targetCurrency),
        ),
      );
    }

    points.sort((a, b) => a.date.compareTo(b.date));
    return points;
  }

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    late final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on TimeoutException {
      throw const FrankfurterTimeoutException();
    } on http.ClientException catch (error) {
      throw FrankfurterNetworkException(error.message);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FrankfurterHttpException(
        statusCode: response.statusCode,
        responseBody: response.body,
      );
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const FrankfurterMalformedResponseException(
          'Expected a JSON object.',
        );
      }
      return Map<String, dynamic>.from(decoded);
    } on FormatException catch (error) {
      throw FrankfurterMalformedResponseException(error.message);
    } on TypeError {
      throw const FrankfurterMalformedResponseException(
        'Response object has invalid field types.',
      );
    }
  }

  Map<String, dynamic> _readRates(Object? value) {
    if (value is! Map) {
      throw const FrankfurterMalformedResponseException(
        'Expected a "rates" object.',
      );
    }

    try {
      return Map<String, dynamic>.from(value);
    } on TypeError {
      throw const FrankfurterMalformedResponseException(
        'The "rates" object has invalid field types.',
      );
    }
  }

  double _readRate(Object? value, String currency) {
    if (value is! num || !value.toDouble().isFinite) {
      throw FrankfurterMalformedResponseException(
        'No valid rate was returned for "$currency".',
      );
    }
    return value.toDouble();
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
