import 'package:flutter/material.dart';

import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';
import 'sales_target_card.dart';
import 'sales_trend_chart.dart';
import '../../shared/widgets/design.dart';

class FinancialTab extends StatelessWidget {
  final Map<String, dynamic> summary;

  /// The figures of the period before, and the dates it covers.
  final Map<String, dynamic> previous;
  final String previousDates;
  final List<Map<String, dynamic>> paymentBreakdown;

  /// Net sales for each day of the period.
  final List<Map<String, dynamic>> salesTrend;
  final DateRange range;

  /// Whether [summary] is about this month, which the sales target is for.
  final bool isThisMonth;

  /// Whether the parlour records expenses. Without them there is no profit.
  final bool showExpenses;

  const FinancialTab({
    super.key,
    required this.summary,
    required this.previous,
    required this.previousDates,
    required this.paymentBreakdown,
    required this.salesTrend,
    required this.range,
    required this.isThisMonth,
    this.showExpenses = true,
  });

  @override
  Widget build(BuildContext context) {
    final grossSales = (summary['gross_sales'] as num? ?? 0).toDouble();
    final discounts = (summary['total_discounts'] as num? ?? 0).toDouble();
    final netSales = (summary['net_sales'] as num? ?? 0).toDouble();
    final collected = (summary['collected'] as num? ?? 0).toDouble();
    final pending = (summary['pending'] as num? ?? 0).toDouble();
    final writtenOff = (summary['written_off'] as num? ?? 0).toDouble();
    final expenses = (summary['total_expenses'] as num? ?? 0).toDouble();
    final profit = (summary['profit'] as num? ?? (collected - expenses)).toDouble();

    final bills = (summary['visit_count'] as num? ?? 0).toInt();
    const money = AppFormatters.formatCurrency;
    const gap = SizedBox(height: AppSpace.l);

    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        ReportSummary(
          label: !showExpenses ? 'Collected' : (profit < 0 ? 'Loss' : 'Profit'),
          value: money(showExpenses ? profit.abs() : collected),
          color: showExpenses && profit < 0 ? AppColors.error : null,
          sentence: showExpenses ? '${money(collected)} collected, ${money(expenses)} spent' : null,
          figures: [
            ('Bills', '$bills'),
            ('Average bill', money(bills == 0 ? 0 : netSales / bills)),
            ('Still to pay', money(pending)),
          ],
        ),
        if (isThisMonth) ...[gap, SalesTargetCard(sales: netSales)],
        if (salesTrend.isNotEmpty) ...[gap, SalesTrendChart(data: salesTrend, range: range)],
        gap,
        _Comparison(
          current: summary,
          previous: previous,
          previousDates: previousDates,
          showExpenses: showExpenses,
        ),
        if (paymentBreakdown.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xl),
          const SectionHeader(title: 'How Customers Paid'),
          const SizedBox(height: AppSpace.s),
          BarList([
            for (final d in paymentBreakdown)
              (
                name: PaymentMethodX.fromString(d['payment_method'] as String? ?? 'OTHER').label,
                value: money((d['total'] as num? ?? 0).toDouble()),
                amount: (d['total'] as num? ?? 0).toDouble(),
                detail: null,
                onTap: null,
              ),
          ]),
        ],
        const SizedBox(height: AppSpace.xl),
        const SectionHeader(title: 'Details'),
        const SizedBox(height: AppSpace.s),
        AppCard(children: [
          ValueRow('Billed before discounts', money(grossSales)),
          ValueRow('Discounts', '- ${money(discounts)}'),
          ValueRow('Net sales', money(netSales)),
          const Divider(height: AppSpace.l),
          ValueRow('Collected', money(collected)),
          ValueRow('Still to pay', money(pending), color: pending > 0 ? AppColors.error : null),
          ValueRow('Written off', money(writtenOff)),
          if (showExpenses) ...[
            const Divider(height: AppSpace.l),
            ValueRow('Expenses', '- ${money(expenses)}'),
            ValueRow('Profit', '${profit < 0 ? '- ' : ''}${money(profit.abs())}', isTotal: true),
          ],
          const SizedBox(height: AppSpace.s),
          Text(
            'Collected money counts on the day it was paid, so it can include older bills.'
            '${showExpenses ? ' Profit is collected money less expenses.' : ''}',
            style: AppText.label,
          ),
        ]),
      ],
    );
  }
}

/// Sales, collected money and expenses next to those of the period before.
class _Comparison extends StatelessWidget {
  final Map<String, dynamic> current;
  final Map<String, dynamic> previous;
  final String previousDates;
  final bool showExpenses;
  const _Comparison({
    required this.current,
    required this.previous,
    required this.previousDates,
    required this.showExpenses,
  });

  @override
  Widget build(BuildContext context) => AppCard(
        children: [
          const Text(
            'Compared With Previous Period',
            style: AppText.heading,
          ),
          const SizedBox(height: 4),
          Text(previousDates, style: AppText.label),
          const SizedBox(height: 8),
          for (final (label, key, moreIsGood) in [
            ('Net Sales', 'net_sales', true),
            ('Collected', 'collected', true),
            if (showExpenses) ('Expenses', 'total_expenses', false),
          ])
            _row(
              label,
              (current[key] as num? ?? 0).toDouble(),
              (previous[key] as num? ?? 0).toDouble(),
              moreIsGood,
            ),
        ],
  );

  Widget _row(String label, double now, double before, bool moreIsGood) {
    final color = now == before
        ? AppColors.textSecondary
        : (now > before) == moreIsGood
        ? AppColors.success
        : AppColors.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppText.body.copyWith(color: AppColors.textPrimary)),
                Text(
                  '${AppFormatters.formatCurrency(now)}, was ${AppFormatters.formatCurrency(before)}',
                  style: AppText.label,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            changeLabel(now, before),
            style: AppText.row.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// How [now] differs from [before], such as `+25%`. There is no percentage of
/// zero, so the amount is given instead.
String changeLabel(double now, double before) {
  if (now == before) return 'No change';
  final sign = now > before ? '+' : '-';
  if (before <= 0) return '$sign${AppFormatters.formatCurrency((now - before).abs())}';
  final percent = (now - before).abs() / before * 100;
  return percent < 1 ? '${sign}under 1%' : '$sign${percent.round()}%';
}
