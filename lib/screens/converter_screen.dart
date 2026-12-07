// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/currency_models.dart';
import '../services/cache_service.dart';
import '../services/frankfurter_api.dart';
import '../services/input_validator.dart';
import 'comparison_screen.dart';

const supportedCurrencies = [
  'EUR',
  'USD',
  'GBP',
  'CHF',
  'JPY',
  'RON',
  'PLN',
  'CAD',
  'AUD',
];

class ConverterScreen extends StatefulWidget {
  const ConverterScreen({
    super.key,
    this.api,
    this.cacheService,
  });

  final FrankfurterApi? api;
  final CacheService? cacheService;

  @override
  State<ConverterScreen> createState() => _ConverterScreenState();
}

class _ConverterScreenState extends State<ConverterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController(text: '1');
  late final FrankfurterApi _api;
  late final CacheService _cacheService;
  late final bool _ownsApi;

  String _base = 'EUR';
  String _target = 'USD';
  CachedCurrencyData? _data;
  bool _loading = true;
  bool _usingCache = false;
  String? _error;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    _ownsApi = widget.api == null;
    _api = widget.api ?? FrankfurterApi();
    _cacheService = widget.cacheService ?? CacheService();
    _refresh();
  }

  @override
  void dispose() {
    _amountController.dispose();
    if (_ownsApi) _api.close();
    super.dispose();
  }

  Future<void> _refresh() async {
    final base = _base;
    final target = _target;
    final version = ++_requestVersion;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final CachedCurrencyData fresh;
      if (base == target) {
        final now = DateTime.now();
        final history = List.generate(
          31,
          (index) => ExchangeRatePoint(
            date: now.subtract(Duration(days: 30 - index)),
            rate: 1,
          ),
        );
        fresh = CachedCurrencyData(
          baseCurrency: base,
          targetCurrency: target,
          currentRate: 1,
          history7Days: history.sublist(24),
          history30Days: history,
          fetchedAt: now,
        );
      } else {
        final results = await Future.wait<Object>([
          _api.getLatestRate(base, target),
          _api.getHistoricalRates(base, target, days: 7),
          _api.getHistoricalRates(base, target, days: 30),
        ]);
        fresh = CachedCurrencyData(
          baseCurrency: base,
          targetCurrency: target,
          currentRate: results[0] as double,
          history7Days: results[1] as List<ExchangeRatePoint>,
          history30Days: results[2] as List<ExchangeRatePoint>,
          fetchedAt: DateTime.now(),
        );
      }

      if (!mounted || version != _requestVersion) return;
      await _cacheService.save(fresh);
      if (!mounted || version != _requestVersion) return;
      setState(() {
        _data = fresh;
        _loading = false;
        _usingCache = false;
      });
    } catch (error) {
      CachedCurrencyData? cached;
      Object? cacheError;
      try {
        cached = await _cacheService.load(base, target);
      } catch (error) {
        cacheError = error;
      }
      if (!mounted || version != _requestVersion) return;
      setState(() {
        _data = cached;
        _loading = false;
        _usingCache = cached != null;
        _error = cached == null
            ? 'Could not load exchange rates: $error'
            : 'Could not refresh rates. Showing saved data.';
        if (cacheError != null) {
          _error = 'Could not load rates or saved data: $cacheError';
        }
      });
    }
  }

  String? _validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter an amount to convert.';
    }
    if (!InputValidator.isValidAmount(value)) {
      return 'Enter a number greater than 0 and no more than 1 trillion.';
    }
    return null;
  }

  void _updateCurrencies({String? base, String? target}) {
    setState(() {
      _base = base ?? _base;
      _target = target ?? _target;
      _data = null;
    });
    _refresh();
  }

  void _openComparison(ComparisonPeriod period) {
    final data = _data;
    if (data == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ComparisonScreen(data: data, initialPeriod: period),
      ),
    );
  }

  String _timestamp(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final amount = double.tryParse(_amountController.text.trim());
    final result =
        amount != null && data != null ? amount * data.currentRate : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Currency exchange'),
        actions: [
          IconButton(
            tooltip: 'Refresh rates',
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Convert with confidence',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('amount-field'),
                      controller: _amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Amount',
                        border: OutlineInputBorder(),
                      ),
                      validator: _validateAmount,
                      onChanged: (_) {
                        _formKey.currentState?.validate();
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _currencySelector(
                            label: 'From',
                            value: _base,
                            onChanged: (value) =>
                                _updateCurrencies(base: value),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Swap currencies',
                          onPressed: () => _updateCurrencies(
                            base: _target,
                            target: _base,
                          ),
                          icon: const Icon(Icons.swap_horiz),
                        ),
                        Expanded(
                          child: _currencySelector(
                            label: 'To',
                            value: _target,
                            onChanged: (value) =>
                                _updateCurrencies(target: value),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () {
                        if (_formKey.currentState!.validate()) {
                          setState(() {});
                        }
                      },
                      child: const Text('Convert'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_error != null)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(child: Text(_error!)),
                    TextButton(
                      onPressed: _loading ? null : _refresh,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          if (data != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Your result',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (_usingCache)
                          const Chip(
                            avatar: Icon(Icons.cloud_off),
                            label: Text('Offline data'),
                          ),
                      ],
                    ),
                    Text(
                      result == null
                          ? 'Enter a valid amount to see the result'
                          : '${amount!.toStringAsFixed(2)} $_base = '
                              '${result.toStringAsFixed(2)} $_target',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '1 $_base = ${data.currentRate.toStringAsFixed(4)} '
                      '$_target',
                    ),
                    const SizedBox(height: 8),
                    Text('Rates updated ${_timestamp(data.fetchedAt)}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text('Rate history', style: Theme.of(context).textTheme.titleLarge),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        _openComparison(ComparisonPeriod.sevenDays),
                    child: const Text('7-day view'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        _openComparison(ComparisonPeriod.thirtyDays),
                    child: const Text('30-day view'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _currencySelector({
    required String label,
    required String value,
    required ValueChanged<String> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          key: ValueKey('$label-$value'),
          value: value,
          isExpanded: true,
          items: [
            for (final currency in supportedCurrencies)
              DropdownMenuItem(value: currency, child: Text(currency)),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
        ),
      ),
    );
  }
}
