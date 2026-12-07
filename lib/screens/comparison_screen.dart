// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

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

  @override
  Widget build(BuildContext context) {
    final points = _points;
    final stats = StatisticsCalculator.calculate(points);
    final trendColor = stats.trend == TrendDirection.growth
        ? Colors.green
        : stats.trend == TrendDirection.decline
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.onSurfaceVariant;
    final trendIcon = stats.trend == TrendDirection.growth
        ? Icons.trending_up
        : stats.trend == TrendDirection.decline
            ? Icons.trending_down
            : Icons.trending_flat;
    final periodLabel =
        _period == ComparisonPeriod.sevenDays ? '7-day' : '30-day';

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.data.baseCurrency} / '
            '${widget.data.targetCurrency} history'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SegmentedButton<ComparisonPeriod>(
            segments: const [
              ButtonSegment(
                value: ComparisonPeriod.sevenDays,
                label: Text('7 days'),
              ),
              ButtonSegment(
                value: ComparisonPeriod.thirtyDays,
                label: Text('30 days'),
              ),
            ],
            selected: {_period},
            onSelectionChanged: (selection) =>
                setState(() => _period = selection.first),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 280,
            child: points.isEmpty
                ? const Center(child: Text('No historical rates available.'))
                : LineChart(_chartData(points)),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$periodLabel statistics',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Icon(trendIcon, color: trendColor),
              const SizedBox(width: 4),
              Text(
                stats.trend.name,
                style: TextStyle(
                  color: trendColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.8,
            children: [
              _StatisticTile('Minimum', stats.min.toStringAsFixed(4)),
              _StatisticTile('Maximum', stats.max.toStringAsFixed(4)),
              _StatisticTile('Average', stats.average.toStringAsFixed(4)),
              _StatisticTile(
                'Absolute change',
                stats.absoluteChange.toStringAsFixed(4),
              ),
              _StatisticTile(
                'Percentage change',
                '${stats.percentChange.toStringAsFixed(2)}%',
              ),
              _StatisticTile('Trend', stats.trend.name),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Rates saved ${_formatTimestamp(widget.data.fetchedAt)}',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  LineChartData _chartData(List<ExchangeRatePoint> points) {
    final rates = points.map((point) => point.rate);
    final minRate = rates.reduce((a, b) => a < b ? a : b);
    final maxRate = rates.reduce((a, b) => a > b ? a : b);
    final spread = maxRate - minRate;
    final padding = spread == 0 ? maxRate.abs() * 0.02 : spread * 0.15;
    final safePadding = padding == 0 ? 0.01 : padding;
    final interval =
        (points.length / 4).ceilToDouble().clamp(1, 1000).toDouble();

    return LineChartData(
      minX: 0,
      maxX: (points.length - 1).clamp(1, 100000).toDouble(),
      minY: minRate - safePadding,
      maxY: maxRate + safePadding,
      gridData: FlGridData(
        drawVerticalLine: false,
        horizontalInterval: spread == 0 ? safePadding : spread / 3,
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
            reservedSize: 56,
            getTitlesWidget: (value, _) => Text(value.toStringAsFixed(3)),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: interval,
            getTitlesWidget: (value, _) {
              final index = value.round();
              if (index < 0 || index >= points.length) {
                return const SizedBox.shrink();
              }
              final date = points[index].date;
              return Text('${date.month}/${date.day}');
            },
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: [
            for (var index = 0; index < points.length; index++)
              FlSpot(index.toDouble(), points[index].rate),
          ],
          isCurved: true,
          barWidth: 3,
          dotData: FlDotData(show: points.length <= 8),
          belowBarData: BarAreaData(
            show: true,
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
          ),
        ),
      ],
    );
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

class _StatisticTile extends StatelessWidget {
  const _StatisticTile(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
