import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';

class ExpensesTab extends StatelessWidget {
  final List<Map<String, dynamic>> expenseByCategory;
  final Map<String, dynamic> summary;

  const ExpensesTab({super.key, required this.expenseByCategory, required this.summary});

  @override
  Widget build(BuildContext context) {
    final total = (summary['total_expenses'] as num? ?? 0).toDouble();
    double amountOf(Map<String, dynamic> row) => (row['total'] as num? ?? 0).toDouble();
    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        ReportSummary(label: tr('Spent'), value: AppFormatters.formatCurrency(total)),
        const SizedBox(height: AppSpace.xl),
        if (expenseByCategory.isEmpty)
          EmptyState(
            title: tr('No Expenses'),
            subtitle: tr('No expenses in this period. Choose another one above.'),
            icon: Icons.receipt_rounded,
          )
        else ...[
          SectionHeader(title: tr('By Category')),
          const SizedBox(height: AppSpace.s),
          BarList([
            for (final row in expenseByCategory)
              (
                name: '${row['name']}',
                value: AppFormatters.formatCurrency(amountOf(row)),
                amount: amountOf(row),
                detail: total <= 0
                    ? null
                    : tr('{amountOf}% of all expenses',
                        {'amountOf': (amountOf(row) / total * 100).toStringAsFixed(0)}),
                onTap: null,
              ),
          ]),
        ],
      ],
    );
  }
}
