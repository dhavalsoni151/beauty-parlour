import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';

/// What each person did, and their commission.
class StaffTab extends StatelessWidget {
  final List<Map<String, dynamic>> sales;
  const StaffTab({super.key, required this.sales});

  @override
  Widget build(BuildContext context) {
    const money = AppFormatters.formatCurrency;
    double figure(Map<String, dynamic> row, String column) => (row[column] as num).toDouble();
    final people = [for (final row in sales) if (row['id'] != null) row];
    if (people.isEmpty) {
      return EmptyState(
        title: tr('Nothing to Show'),
        subtitle: tr('Add your staff under More, then choose who did each service on a bill.'),
        icon: Icons.badge_rounded,
      );
    }
    double sum(String column) => people.fold(0, (total, row) => total + figure(row, column));
    final commission = sum('commission');
    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        ReportSummary(
          label: tr('Services by staff'),
          value: money(sum('revenue')),
          sentence: commission > 0 ? tr('{commission} commission',
              {'commission': money(commission)}) : null,
        ),
        const SizedBox(height: AppSpace.xl),
        SectionHeader(title: tr('Each Person')),
        const SizedBox(height: AppSpace.s),
        BarList([
          for (final row in sales)
            (
              name: '${row['name'] ?? tr('No one chosen')}',
              value: money(figure(row, 'revenue')),
              amount: figure(row, 'revenue'),
              detail: [
                row['quantity'] == 1 ? tr('1 service') : tr('{quantity} services',
                    {'quantity': row['quantity']}),
                if (figure(row, 'commission') > 0) tr('{commission} commission',
                    {'commission': money(figure(row, 'commission'))}),
              ].join(', '),
              onTap: null,
            ),
        ]),
        const SizedBox(height: AppSpace.s),
        Text(
          tr('Before discounts on the whole bill. Products are left out. Commission you pay is not '
          'added to expenses by itself.'),
          style: context.text.label,
        ),
      ],
    );
  }
}
