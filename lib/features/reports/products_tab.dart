import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';

/// Products sold on bills, separate from services.
class ProductsTab extends StatelessWidget {
  final List<Map<String, dynamic>> sales;
  const ProductsTab({super.key, required this.sales});

  @override
  Widget build(BuildContext context) {
    const money = AppFormatters.formatCurrency;
    double figure(Map<String, dynamic> row, String column) => (row[column] as num).toDouble();
    double sum(String column) => sales.fold(0, (total, row) => total + figure(row, column));
    if (sales.isEmpty) {
      return EmptyState(
        title: tr('Nothing to Show'),
        subtitle: tr('No products were sold in this period. Choose another one above.'),
        icon: Icons.inventory_2_rounded,
      );
    }
    final revenue = sum('revenue');
    final cost = sum('cost');
    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        ReportSummary(
          label: tr('Product sales'),
          value: money(revenue),
          figures: [
            (tr('Sold'), '${sum('quantity').toInt()}'),
            (tr('They cost you'), money(cost)),
            (tr('Sales less cost'), '${revenue < cost ? '- ' : ''}${money((revenue - cost).abs())}'),
          ],
        ),
        const SizedBox(height: AppSpace.xl),
        SectionHeader(title: tr('Sold')),
        const SizedBox(height: AppSpace.s),
        BarList([
          for (final row in sales)
            (
              name: '${row['name']}',
              value: money(figure(row, 'revenue')),
              amount: figure(row, 'revenue'),
              detail: tr('{quantity} sold, bought for {cost}',
                  {'quantity': row['quantity'], 'cost': money(figure(row, 'cost'))}),
              onTap: () => context.push('/product/${row['id']}'),
            ),
        ]),
        const SizedBox(height: AppSpace.s),
        Text(tr('Before discounts on the whole bill.'), style: context.text.label),
      ],
    );
  }
}
