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

  String _baseCurrency = 'EUR';
  String _targetCurrency = 'USD';
  CachedCurrencyData? _data;
  bool _isLoading = true;
  bool _isUsingCache = false;
  String? _errorMessage;
  double? _convertedAmount;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    _ownsApi = widget.api == null;
    _api = widget.api ?? FrankfurterApi();
    _cacheService = widget.cacheService ?? CacheService();
    _refreshRates();
  }

  @override
  void dispose() {
    _amountController.dispose();
    if (_ownsApi) {
      _api.close();
    }
    super.dispose();
  }

  Future<void> _refreshRates() async {
    final baseCurrency = _baseCurrency;
    final targetCurrency = _targetCurrency;
    final requestVersion = ++_requestVersion;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final CachedCurrencyData freshData;
      if (baseCurrency == targetCurrency) {
        final now = DateTime.now();
        final flatHistory = List.generate(
          31,
          (index) => ExchangeRatePoint(
            date: now.subtract(Duration(days: 30 - index)),
            rate: 1,
          ),
        );
        freshData = CachedCurrencyData(
          baseCurrency: baseCurrency,
          targetCurrency: targetCurrency,
          currentRate: 1,
          history7Days: flatHistory.sublist(24),
          history30Days: flatHistory,
          fetchedAt: now,
        );
      } else {
        final results = await Future.wait<Object>([
          _api.getLatestRate(baseCurrency, targetCurrency),
          _api.getHistoricalRates(baseCurrency, targetCurrency, days: 7),
          _api.getHistoricalRates(baseCurrency, targetCurrency, days: 30),
        ]);
        freshData = CachedCurrencyData(
          baseCurrency: baseCurrency,
          targetCurrency: targetCurrency,
          currentRate: results[0] as double,
          history7Days: results[1] as List<ExchangeRatePoint>,
          history30Days: results[2] as List<ExchangeRatePoint>,
          fetchedAt: DateTime.now(),
        );
      }

      if (!mounted || requestVersion != _requestVersion) return;
      await _cacheService.save(freshData);
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _data = freshData;
        _isLoading = false;
        _isUsingCache = false;
        _updateConversion();
      });
    } catch (error) {
      CachedCurrencyData? cachedData;
      Object? cacheError;
      try {
        cachedData = await _cacheService.load(baseCurrency, targetCurrency);
      } catch (error) {
        cacheError = error;
      }

      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _data = cachedData;
        _isLoading = false;
        _isUsingCache = cachedData != null;
        _errorMessage = cachedData == null
            ? 'Could not load exchange rates: $error'
            : 'Could not refresh rates. Showing saved data.';
        if (cacheError != null) {
          _errorMessage = 'Could not load rates or saved data: $cacheError';
        }
        _updateConversion();
      });
    }
  }

  void _updateConversion() {
    final amount = double.tryParse(_amountController.text.trim());
    _convertedAmount =
        amount != null && _data != null ? amount * _data!.currentRate : null;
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

  void _convert() {
    if (!_formKey.currentState!.validate()) return;
    setState(_updateConversion);
  }

  void _changeCurrency({
    String? baseCurrency,
    String? targetCurrency,
  }) {
    setState(() {
      if (baseCurrency != null) _baseCurrency = baseCurrency;
      if (targetCurrency != null) _targetCurrency = targetCurrency;
      _data = null;
      _convertedAmount = null;
    });
    _refreshRates();
  }

  void _openComparison(ComparisonPeriod period) {
    final data = _data;
    if (data == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ComparisonScreen(
          data: data,
          initialPeriod: period,
        ),
      ),
    );
  }

  String _formatAmount(double value) => value.toStringAsFixed(2);

  String _formatTimestamp(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/${local.month.toString().padLeft(2, '0')}/${local.year} '
        '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Currency exchange'),
        actions: [
          IconButton(
            tooltip: 'Refresh rates',
            onPressed: _isLoading ? null : _refreshRates,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(
              'Convert with confidence',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Live exchange rates and recent market movement.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 22),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Amount',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        key: const Key('amount-field'),
                        controller: _amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Enter amount',
                          prefixIcon: Icon(Icons.payments_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: _validateAmount,
                        onChanged: (_) {
                          if (_formKey.currentState?.validate() ?? false) {
                            setState(_updateConversion);
                          } else {
                            setState(() => _convertedAmount = null);
                          }
                        },
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _currencyDropdown(
                              label: 'From',
                              value: _baseCurrency,
                              onChanged: (value) => _changeCurrency(
                                baseCurrency: value,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: IconButton.filledTonal(
                              tooltip: 'Swap currencies',
                              onPressed: () => _changeCurrency(
                                baseCurrency: _targetCurrency,
                                targetCurrency: _baseCurrency,
                              ),
                              icon: const Icon(Icons.swap_horiz),
                            ),
                          ),
                          Expanded(
                            child: _currencyDropdown(
                              label: 'To',
                              value: _targetCurrency,
                              onChanged: (value) => _changeCurrency(
                                targetCurrency: value,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: _isLoading ? null : _convert,
                        icon: const Icon(Icons.currency_exchange),
                        label: const Text('Convert'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              ),
            if (_errorMessage != null)
              _StatusMessage(
                message: _errorMessage!,
                isError: data == null,
                action: TextButton.icon(
                  onPressed: _isLoading ? null : _refreshRates,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ),
            if (data != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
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
                          if (_isUsingCache)
                            const Chip(
                              avatar: Icon(Icons.cloud_off, size: 16),
                              label: Text('Offline data'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _convertedAmount == null
                            ? 'Enter a valid amount to see the result'
                            : '${_formatAmount(double.tryParse(_amountController.text.trim()) ?? 0)} '
                                '$_baseCurrency = '
                                '${_formatAmount(_convertedAmount!)} '
                                '$_targetCurrency',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '1 $_baseCurrency = '
                        '${data.currentRate.toStringAsFixed(4)} '
                        '$_targetCurrency',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Rates updated ${_formatTimestamp(data.fetchedAt)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Rate history',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          _openComparison(ComparisonPeriod.sevenDays),
                      icon: const Icon(Icons.show_chart),
                      label: const Text('7-day view'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          _openComparison(ComparisonPeriod.thirtyDays),
                      icon: const Icon(Icons.stacked_line_chart),
                      label: const Text('30-day view'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _currencyDropdown({
    required String label,
    required String value,
    required ValueChanged<String> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          key: ValueKey('$label-$value'),
          value: value,
          isExpanded: true,
          items: supportedCurrencies
              .map(
                (currency) => DropdownMenuItem(
                  value: currency,
                  child: Text(currency),
                ),
              )
              .toList(),
          onChanged: (currency) {
            if (currency != null) onChanged(currency);
          },
        ),
      ),
    );
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({
    required this.message,
    required this.isError,
    required this.action,
  });

  final String message;
  final bool isError;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final color = isError
        ? Theme.of(context).colorScheme.errorContainer
        : Theme.of(context).colorScheme.secondaryContainer;
    return Card(
      color: color,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Expanded(child: Text(message)),
            action,
          ],
        ),
      ),
    );
  }
}
