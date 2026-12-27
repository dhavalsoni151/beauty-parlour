import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/design.dart';

/// Net sales over [range]: a bar for each day, or for each month when it is
/// longer than two months. The exact amount of the best one is written above,
/// and of any other after tapping it.
class SalesTrendChart extends StatefulWidget {
  /// The `date` and `sales` of each day that had any.
  final List<Map<String, dynamic>> data;
  final DateRange range;
  const SalesTrendChart({super.key, required this.data, required this.range});

  @override
  State<SalesTrendChart> createState() => _SalesTrendChartState();
}

class _SalesTrendChartState extends State<SalesTrendChart> {
  DateTime? _tapped;

  bool get _byMonth => DateUtils.dateOnly(widget.range.end)
          .difference(DateUtils.dateOnly(widget.range.start))
          .inDays >
      62;

  /// Every day or month of the range, including those without sales.
  Map<DateTime, double> get _bars {
    final start = DateUtils.dateOnly(widget.range.start);
    final bars = <DateTime, double>{};
    if (_byMonth) {
      for (var m = DateTime(start.year, start.month);
          !m.isAfter(widget.range.end);
          m = DateTime(m.year, m.month + 1)) {
        bars[m] = 0;
      }
    } else {
      for (var d = start; !d.isAfter(widget.range.end); d = DateUtils.addDaysToDate(d, 1)) {
        bars[d] = 0;
      }
    }
    for (final row in widget.data) {
      final day = DateTime.parse(row['date'] as String);
      final key = _byMonth ? DateTime(day.year, day.month) : day;
      bars[key] = (bars[key] ?? 0) + (row['sales'] as num? ?? 0).toDouble();
    }
    return bars;
  }

  String _name(DateTime date) =>
      _byMonth ? AppFormatters.formatMonthYear(date) : AppFormatters.formatDayMonth(date);

  @override
  Widget build(BuildContext context) {
    final bars = _bars;
    final dates = bars.keys.toList();
    if (dates.length < 2) return const SizedBox.shrink();
    final best = dates.reduce((a, b) => bars[b]! > bars[a]! ? b : a);
    final shown = bars.containsKey(_tapped) ? _tapped! : best;
    final most = bars[best]!;
    // The first, middle and last, so labels never run into each other.
    final labelled = {0, if (dates.length > 6) dates.length ~/ 2, dates.length - 1};

    return AppCard(
      children: [
        Text(_byMonth ? tr('Sales by Month') : tr('Sales by Day'), style: context.text.heading),
        const SizedBox(height: AppSpace.xs),
        Text(
          '${shown != best ? _name(shown) : _byMonth ? tr('Best month: {month}', {'month': _name(shown)}) : tr('Best day: {day}', {'day': _name(shown)})}, '
          '${AppFormatters.formatCurrency(bars[shown]!)}',
          style: context.text.row,
        ),
        Text(tr('Tap a bar to see its amount.'), style: context.text.label),
        const SizedBox(height: AppSpace.l),
        Semantics(
          label: _byMonth
              ? tr('Sales for each month. Best: {name}, {amount}.',
                  {'name': _name(best), 'amount': AppFormatters.formatCurrency(most)})
              : tr('Sales for each day. Best: {name}, {amount}.',
                  {'name': _name(best), 'amount': AppFormatters.formatCurrency(most)}),
          excludeSemantics: true,
          child: SizedBox(
            height: 160,
            child: LayoutBuilder(
              builder: (context, box) => BarChart(
                BarChartData(
                  minY: 0,
                  maxY: most <= 0 ? 1 : most,
                  alignment: BarChartAlignment.spaceBetween,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    horizontalInterval: most <= 0 ? 1 : most / 2,
                    getDrawingHorizontalLine: (_) =>
                        FlLine(color: context.colors.divider, strokeWidth: 1),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (x, meta) {
                          final i = x.toInt();
                          if (!labelled.contains(i)) return const SizedBox.shrink();
                          return SideTitleWidget(
                            axisSide: meta.axisSide,
                            fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                            child: Text(_name(dates[i]), style: context.text.label),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    handleBuiltInTouches: false,
                    touchExtraThreshold: const EdgeInsets.symmetric(horizontal: 6, vertical: 160),
                    touchCallback: (event, response) {
                      final i = response?.spot?.touchedBarGroupIndex;
                      if (i != null && event.isInterestedForInteractions) {
                        setState(() => _tapped = dates[i]);
                      }
                    },
                  ),
                  barGroups: [
                    for (final (i, date) in dates.indexed)
                      BarChartGroupData(x: i, barRods: [
                        BarChartRodData(
                          toY: bars[date]!,
                          width: (box.maxWidth / dates.length - 2).clamp(2.0, 24.0),
                          color: date == shown
                              ? context.brandColor
                              : context.colors.textSecondary.withValues(alpha: 0.4),
                          borderRadius:
                              const BorderRadius.vertical(top: Radius.circular(AppRadius.small)),
                        ),
                      ]),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
