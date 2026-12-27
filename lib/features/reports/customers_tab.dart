import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/app_feature.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';
import '../../shared/widgets/design.dart';

class CustomersTab extends StatelessWidget {
  final List<Map<String, dynamic>> topCustomers;
  final List<Map<String, dynamic>> topReferrers;
  final Map<String, dynamic> summary;
  final String sort;
  final ValueChanged<String> onSortChanged;

  const CustomersTab({
    super.key,
    required this.topCustomers,
    required this.topReferrers,
    required this.summary,
    required this.sort,
    required this.onSortChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppCard(
          divided: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpace.l),
              child: Figures([
                ('New customers', '${summary['new_customers'] ?? 0}'),
                ('Came back', '${summary['returning_customers'] ?? 0}'),
              ]),
            ),
            if (context.shows(AppFeature.reminders))
              AppRow(
                title: 'Lost Regular Customers',
                subtitle: 'Who came regularly and has stopped',
                onTap: () => context.push('/lost-customers'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        SortChips(
          value: sort,
          options: const {
            'revenue': 'Highest Spending',
            'visits': 'Most Frequent',
            'pending': 'Most Still to Pay',
            'written_off': 'Written Off',
          },
          onChanged: onSortChanged,
        ),
        const SizedBox(height: 16),
        if (topCustomers.isEmpty)
          const EmptyState(
            title: 'Nothing to Show',
            subtitle: 'No visits in this period. Choose another one above.',
            icon: Icons.people_rounded,
          )
        else
          BarList([for (final c in topCustomers) _bar(context, c)]),
        if (topReferrers.isNotEmpty) ...[
          const SizedBox(height: 16),
          const SectionHeader(title: 'Top Referrers'),
          const SizedBox(height: 4),
          const Text(
            'Who referred the customers added in this period',
            style: AppText.label,
          ),
          const SizedBox(height: 8),
          BarList([
            for (final r in topReferrers)
              (
                name: '${r['name']}',
                value: '${r['referred']}',
                amount: (r['referred'] as num).toDouble(),
                detail: null,
                onTap: null,
              ),
          ]),
        ],
      ],
    );
  }

  /// The bar for a customer, by the figure [sort] orders by.
  BarItem _bar(BuildContext context, Map<String, dynamic> c) {
    double figure(String column) => (c[column] as num? ?? 0).toDouble();
    String money(String column) => AppFormatters.formatCurrency(figure(column));
    final visits = figure('visit_count').toInt();
    final (column, value) = switch (sort) {
      'visits' => ('visit_count', visits == 1 ? '1 visit' : '$visits visits'),
      'pending' => ('pending', money('pending')),
      'written_off' => ('written_off', money('written_off')),
      _ => ('collected', money('collected')),
    };
    return (
      name: '${c['name']}',
      value: value,
      amount: figure(column),
      detail: [
        if (sort != 'visits') visits == 1 ? '1 visit' : '$visits visits',
        if (column != 'collected') '${money('collected')} paid',
        if (column != 'pending' && figure('pending') > 0) '${money('pending')} still to pay',
        if (column != 'written_off' && figure('written_off') > 0)
          '${money('written_off')} written off',
        if (c['last_visit'] != null)
          'last came ${AppFormatters.formatDate(DateTime.parse(c['last_visit'] as String))}',
      ].join(', '),
      onTap: () => context.push('/customer/${c['id']}/profile'),
    );
  }
}
