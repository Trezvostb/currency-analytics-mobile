import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/currency_models.dart';
import '../services/statistics_calculator.dart';

enum ComparisonPeriod { sevenDays, thirtyDays }

class ComparisonScreen extends StatefulWidget {
  const ComparisonScreen({
    super.key,
    required this.data,
    this.initialPeriod = ComparisonPeriod.sevenDays,
  });

  final CachedCurrencyData data;
  final ComparisonPeriod initialPeriod;

  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  late ComparisonPeriod _period = widget.initialPeriod;

  List<ExchangeRatePoint> get _points => _period == ComparisonPeriod.sevenDays
      ? widget.data.history7Days
      : widget.data.history30Days;

  PeriodStatistics get _statistics => StatisticsCalculator.calculate(_points);

  @override
  Widget build(BuildContext context) {
    final points = _points;
    final statistics = _statistics;
    final isGrowth = statistics.trend == TrendDirection.growth;
    final isDecline = statistics.trend == TrendDirection.decline;
    final trendColor = isGrowth
        ? const Color(0xFF16845B)
        : isDecline
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.onSurfaceVariant;
    final trendIcon = isGrowth
        ? Icons.trending_up
        : isDecline
            ? Icons.trending_down
            : Icons.trending_flat;

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.data.baseCurrency} / '
            '${widget.data.targetCurrency} history'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            SegmentedButton<ComparisonPeriod>(
              segments: const [
                ButtonSegment(
                  value: ComparisonPeriod.sevenDays,
                  label: Text('7 days'),
                  icon: Icon(Icons.calendar_view_week),
                ),
                ButtonSegment(
                  value: ComparisonPeriod.thirtyDays,
                  label: Text('30 days'),
                  icon: Icon(Icons.calendar_month),
                ),
              ],
              selected: {_period},
              onSelectionChanged: (selection) {
                setState(() => _period = selection.first);
              },
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Exchange rate',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 20),
                    if (points.isEmpty)
                      const SizedBox(
                        height: 240,
                        child: Center(
                          child: Text('No historical rates are available.'),
                        ),
                      )
                    else
                      SizedBox(
                        height: 240,
                        child: LineChart(_chartData(points)),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_period == ComparisonPeriod.sevenDays ? '7' : '30'}-day statistics',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(trendIcon, color: trendColor),
                const SizedBox(width: 4),
                Text(
                  _trendLabel(statistics.trend),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: trendColor,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.65,
              children: [
                _StatisticCard(
                  label: 'Minimum',
                  value: statistics.min.toStringAsFixed(4),
                ),
                _StatisticCard(
                  label: 'Maximum',
                  value: statistics.max.toStringAsFixed(4),
                ),
                _StatisticCard(
                  label: 'Average',
                  value: statistics.average.toStringAsFixed(4),
                ),
                _StatisticCard(
                  label: 'Absolute change',
                  value: _signed(statistics.absoluteChange),
                ),
                _StatisticCard(
                  label: 'Percentage change',
                  value: '${_signed(statistics.percentChange)}%',
                ),
                _StatisticCard(
                  label: 'Trend',
                  value: _trendLabel(statistics.trend),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Rates saved ${_formatTimestamp(widget.data.fetchedAt)}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  LineChartData _chartData(List<ExchangeRatePoint> points) {
    final rates = points.map((point) => point.rate);
    final lowestRate = rates.reduce((a, b) => a < b ? a : b);
    final highestRate = rates.reduce((a, b) => a > b ? a : b);
    final spread = highestRate - lowestRate;
    final padding = spread == 0 ? highestRate.abs() * 0.02 : spread * 0.15;
    final safePadding = padding == 0 ? 0.01 : padding;
    final interval =
        (points.length / 4).ceilToDouble().clamp(1, 1000).toDouble();

    return LineChartData(
      minX: 0,
      maxX: (points.length - 1).clamp(1, 100000).toDouble(),
      minY: lowestRate - safePadding,
      maxY: highestRate + safePadding,
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: spread == 0 ? safePadding : spread / 3,
        getDrawingHorizontalLine: (_) => FlLine(
          color: Theme.of(context).colorScheme.outlineVariant,
          strokeWidth: 0.7,
        ),
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 54,
            getTitlesWidget: (value, meta) => Text(
              value.toStringAsFixed(3),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 30,
            interval: interval,
            getTitlesWidget: (value, meta) {
              final index = value.round();
              if (index < 0 || index >= points.length) {
                return const SizedBox.shrink();
              }
              final date = points[index].date;
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${date.month}/${date.day}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              );
            },
          ),
        ),
      ),
      borderData: FlBorderData(show: false),
      lineTouchData: const LineTouchData(
        touchTooltipData: LineTouchTooltipData(),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: [
            for (var index = 0; index < points.length; index++)
              FlSpot(index.toDouble(), points[index].rate),
          ],
          isCurved: true,
          color: Theme.of(context).colorScheme.primary,
          barWidth: 3,
          dotData: FlDotData(show: points.length <= 8),
          belowBarData: BarAreaData(
            show: true,
            color: Theme.of(context).colorScheme.primary.withValues(
                  alpha: 0.1,
                ),
          ),
        ),
      ],
    );
  }

  String _signed(double value) {
    final prefix = value > 0 ? '+' : '';
    return '$prefix${value.toStringAsFixed(4)}';
  }

  String _trendLabel(TrendDirection trend) {
    return switch (trend) {
      TrendDirection.growth => 'growth',
      TrendDirection.decline => 'decline',
      TrendDirection.unchanged => 'unchanged',
    };
  }

  String _formatTimestamp(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }
}

class _StatisticCard extends StatelessWidget {
  const _StatisticCard({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
