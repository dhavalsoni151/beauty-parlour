import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/package_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';
import '../../shared/widgets/design.dart';

class PackagesTab extends StatelessWidget {
  final List<Map<String, dynamic>> sales;
  final List<Map<String, dynamic>> usage;
  final Map<String, dynamic> discountSummary;
  final Map<String, List<Package>> expiry;

  const PackagesTab({
    super.key,
    required this.sales,
    required this.usage,
    required this.discountSummary,
    required this.expiry,
  });

  @override
  Widget build(BuildContext context) {
    final normalValue = (discountSummary['normal_value'] as num? ?? 0).toDouble();
    final revenue = (discountSummary['revenue'] as num? ?? 0).toDouble();
    final discount = (discountSummary['discount'] as num? ?? 0).toDouble();
    const money = AppFormatters.formatCurrency;
    final expiringSoon = expiry['expiringSoon'] ?? const <Package>[];
    final expired = expiry['expired'] ?? const <Package>[];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ReportSummary(
          label: tr('Package sales'),
          value: money(revenue),
          sentence: tr('Customers saved {discount} on {normalValue}',
              {'discount': money(discount), 'normalValue': money(normalValue)}),
        ),
        const SizedBox(height: AppSpace.xl),
        SectionHeader(title: tr('Sold')),
        const SizedBox(height: AppSpace.s),
        if (sales.isEmpty)
          Text(tr('No package sales in this period.'), style: context.text.body)
        else
          BarList([
            for (final row in sales)
              (
                name: row['package_name'] as String? ?? tr('Package'),
                value: money((row['revenue'] as num? ?? 0).toDouble()),
                amount: (row['revenue'] as num? ?? 0).toDouble(),
                detail: row['times_used'] == 1
                  ? tr('Sold once, saved {amount}', {'amount': money((row['discount'] as num? ?? 0).toDouble())})
                  : tr('Sold {count} times, saved {amount}',
                      {'count': row['times_used'], 'amount': money((row['discount'] as num? ?? 0).toDouble())}),
                onTap: null,
              ),
          ]),
        if (expiringSoon.isNotEmpty || expired.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xl),
          SectionHeader(title: tr('Ending')),
          const SizedBox(height: AppSpace.s),
          AppCard(
            divided: true,
            children: [
              for (final (packages, label, color) in [
                (expiringSoon, tr('Ends soon'), context.colors.warning),
                (expired, tr('Expired'), context.colors.textSecondary),
              ])
                for (final p in packages)
                  AppRow(
                    title: p.name,
                    subtitle: tr('Valid to {dateTime}',
                        {'dateTime': AppFormatters.formatDate(DateTime.parse(p.expiryDate))}),
                    trailing: StatusLabel(label, Icons.schedule_rounded, color),
                  ),
            ],
          ),
        ],
        if (usage.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xl),
          SectionHeader(title: tr('Every Sale')),
          const SizedBox(height: AppSpace.s),
          AppCard(
            divided: true,
            children: [
              for (final row in usage)
                AppRow(
                  title: row['customer_name'] as String? ?? '',
                  subtitle: [
                    row['package_name'] as String? ?? '',
                    if (DateTime.tryParse(row['visit_date'] as String? ?? '') case final date?)
                      AppFormatters.formatDate(date),
                  ].join(', '),
                  trailing: Text(money((row['amount'] as num? ?? 0).toDouble()),
                      style: context.text.row),
                  onTap: () => context.push('/visit/${row['visit_id']}'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
