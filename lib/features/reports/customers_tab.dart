import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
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
                (tr('New customers'), '${summary['new_customers'] ?? 0}'),
                (tr('Came back'), '${summary['returning_customers'] ?? 0}'),
              ]),
            ),
            if (context.shows(AppFeature.reminders))
              AppRow(
                title: tr('Lost Regular Customers'),
                subtitle: tr('Who came regularly and has stopped'),
                onTap: () => context.push('/lost-customers'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        SortChips(
          value: sort,
          options: {
            'revenue': tr('Highest Spending'),
            'visits': tr('Most Frequent'),
            'pending': tr('Most Still to Pay'),
            'written_off': tr('Written Off'),
          },
          onChanged: onSortChanged,
        ),
        const SizedBox(height: 16),
        if (topCustomers.isEmpty)
          EmptyState(
            title: tr('Nothing to Show'),
            subtitle: tr('No visits in this period. Choose another one above.'),
            icon: Icons.people_rounded,
          )
        else
          BarList([for (final c in topCustomers) _bar(context, c)]),
        if (topReferrers.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionHeader(title: tr('Top Referrers')),
          const SizedBox(height: 4),
          Text(
            tr('Who referred the customers added in this period'),
            style: context.text.label,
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
      'visits' => ('visit_count', visits == 1 ? tr('1 visit') : tr('{visits} visits',
          {'visits': visits})),
      'pending' => ('pending', money('pending')),
      'written_off' => ('written_off', money('written_off')),
      _ => ('collected', money('collected')),
    };
    return (
      name: '${c['name']}',
      value: value,
      amount: figure(column),
      detail: [
        if (sort != 'visits') visits == 1 ? tr('1 visit') : tr('{visits} visits',
            {'visits': visits}),
        if (column != 'collected') tr('{amount} paid', {'amount': money('collected')}),
        if (column != 'pending' && figure('pending') > 0) tr('{amount} still to pay',
            {'amount': money('pending')}),
        if (column != 'written_off' && figure('written_off') > 0)
          tr('{amount} written off', {'amount': money('written_off')}),
        if (c['last_visit'] != null)
          tr('last came {dateTime}',
              {'dateTime': AppFormatters.formatDate(DateTime.parse(c['last_visit'] as String))}),
      ].join(', '),
      onTap: () => context.push('/customer/${c['id']}/profile'),
    );
  }
}
