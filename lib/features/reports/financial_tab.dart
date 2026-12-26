import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';

class FinancialTab extends StatelessWidget {
  final Map<String, dynamic> summary;
  final List<Map<String, dynamic>> paymentBreakdown;

  const FinancialTab({super.key, required this.summary, required this.paymentBreakdown});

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
              const Text(
                'Profit & Loss',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _PLRow('Gross Billed', grossSales, AppColors.textPrimary, isBold: true),
              _PLRow('Discounts', -discounts, AppColors.success),
              _PLRow('Net Sales', netSales, AppColors.textPrimary, isDivider: true, isBold: true),
              _PLRow('Collected (cash in)', collected, AppColors.success, isBold: true),
              _PLRow('Pending Receivable', pending, AppColors.error),
              _PLRow('Written Off', writtenOff, AppColors.writtenOff, isDivider: true),
              _PLRow('Expenses', -expenses, AppColors.error, isDivider: true),
              _PLRow(
                'Profit (collected − expenses)',
                profit,
                profit >= 0 ? AppColors.success : AppColors.error,
                isBold: true,
                isLarge: true,
              ),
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
                          _methodLabel(d['payment_method'] as String? ?? ''),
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

  String _methodLabel(String m) {
    switch (m) {
      case 'CASH':
        return 'Cash';
      case 'UPI':
        return 'UPI';
      case 'CARD':
        return 'Card';
      case 'BANK_TRANSFER':
        return 'Bank Transfer';
      default:
        return 'Other';
    }
  }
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
