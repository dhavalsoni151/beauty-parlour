import 'package:flutter/material.dart';

import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';

class FinancialTab extends StatelessWidget {
  final Map<String, dynamic> summary;

  /// The figures of the period before, and the dates it covers.
  final Map<String, dynamic> previous;
  final String previousDates;
  final List<Map<String, dynamic>> paymentBreakdown;

  /// Whether the parlour records expenses. Without them there is no profit.
  final bool showExpenses;

  const FinancialTab({
    super.key,
    required this.summary,
    required this.previous,
    required this.previousDates,
    required this.paymentBreakdown,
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                showExpenses ? 'Profit & Loss' : 'Sales',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _PLRow('Gross Billed', grossSales, AppColors.textPrimary, isBold: true),
              _PLRow('Discounts', 0 - discounts, AppColors.success),
              _PLRow('Net Sales', netSales, AppColors.textPrimary, isDivider: true, isBold: true),
              _PLRow('Collected (cash in)', collected, AppColors.success, isBold: true),
              _PLRow('Pending Receivable', pending, AppColors.error),
              _PLRow('Written Off', writtenOff, AppColors.writtenOff, isDivider: true),
              if (showExpenses) ...[
                _PLRow('Expenses', 0 - expenses, AppColors.error, isDivider: true),
                _PLRow(
                  'Profit (collected − expenses)',
                  profit,
                  profit >= 0 ? AppColors.success : AppColors.error,
                  isBold: true,
                  isLarge: true,
                ),
              ],
              const SizedBox(height: 6),
              const Text(
                'Collected money counts on the day it was paid, so it can include '
                'older bills. Pending and written-off amounts are NOT counted as '
                'collected cash.',
                style: TextStyle(fontSize: 11, color: AppColors.textHint),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _Comparison(
          current: summary,
          previous: previous,
          previousDates: previousDates,
          showExpenses: showExpenses,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'Total Bills',
                value: '${summary['visit_count'] ?? 0}',
                icon: Icons.receipt_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                title: 'Avg Bill',
                value: (summary['visit_count'] as num? ?? 0) > 0
                    ? AppFormatters.formatCurrency(
                        netSales / (summary['visit_count'] as num).toDouble(),
                      )
                    : '₹0',
                icon: Icons.analytics_rounded,
                color: AppColors.secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (paymentBreakdown.isNotEmpty) ...[
          const Text(
            'Payment Methods',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              children: paymentBreakdown.asMap().entries.map((e) {
                final d = e.value;
                final color = AppColors.chartColors[e.key % AppColors.chartColors.length];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          PaymentMethodX.fromString(
                            d['payment_method'] as String? ?? 'OTHER',
                          ).label,
                          style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                        ),
                      ),
                      Text(
                        AppFormatters.formatCurrency((d['total'] as num? ?? 0).toDouble()),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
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
  Widget build(BuildContext context) => ReportCard(
    radius: 16,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Compared With Previous Period',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(previousDates, style: const TextStyle(fontSize: 12, color: AppColors.textHint)),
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
      ),
    ),
  );

  Widget _row(String label, double now, double before, bool moreIsGood) {
    final color = now == before
        ? AppColors.textSecondary
        : (now > before) == moreIsGood
        ? AppColors.success
        : AppColors.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary)),
                Text(
                  '${AppFormatters.formatCurrency(now)}, was ${AppFormatters.formatCurrency(before)}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            changeLabel(now, before),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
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

class _PLRow extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  final bool isDivider;
  final bool isBold;
  final bool isLarge;

  const _PLRow(
    this.label,
    this.value,
    this.color, {
    this.isDivider = false,
    this.isBold = false,
    this.isLarge = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (isDivider) const Divider(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: isLarge ? 15 : 13,
                    fontWeight: isBold ? FontWeight.w700 : FontWeight.normal,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                value < 0
                    ? '- ${AppFormatters.formatCurrency(-value)}'
                    : AppFormatters.formatCurrency(value),
                style: TextStyle(
                  fontSize: isLarge ? 16 : 13,
                  fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
