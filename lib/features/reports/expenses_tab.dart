import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';

class ExpensesTab extends StatelessWidget {
  final List<Map<String, dynamic>> expenseByCategory;
  final Map<String, dynamic> summary;

  const ExpensesTab({super.key, required this.expenseByCategory, required this.summary});

  @override
  Widget build(BuildContext context) {
    final total = (summary['total_expenses'] as num? ?? 0).toDouble();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StatCard(
          title: 'Total Expenses',
          value: AppFormatters.formatCurrency(total),
          icon: Icons.receipt_rounded,
          color: AppColors.warning,
        ),
        const SizedBox(height: 16),
        if (expenseByCategory.isEmpty)
          const EmptyState(
            title: 'No Expenses',
            subtitle: 'No expenses in this period',
            icon: Icons.receipt_rounded,
          )
        else ...[
          const Text(
            'By Category',
            style: AppText.row,
          ),
          const SizedBox(height: 12),
          ...expenseByCategory.asMap().entries.map((e) {
            final c = e.value;
            final amount = (c['total'] as num? ?? 0).toDouble();
            final color = AppColors.chartColors[e.key % AppColors.chartColors.length];
            final pct = total > 0 ? amount / total : 0.0;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.medium),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${c['name']}',
                          style: AppText.row,
                        ),
                      ),
                      Text(
                        AppFormatters.formatCurrency(amount),
                        style: AppText.row.copyWith(color: color),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(pct * 100).toStringAsFixed(0)}%',
                        style: AppText.label,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.small),
                    child: LinearProgressIndicator(
                      value: pct,
                      backgroundColor: color.withValues(alpha: 0.15),
                      valueColor: AlwaysStoppedAnimation(color),
                      minHeight: 5,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}
