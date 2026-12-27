import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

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
          label: 'Package sales',
          value: money(revenue),
          sentence: 'Customers saved ${money(discount)} on ${money(normalValue)}',
        ),
        const SizedBox(height: AppSpace.xl),
        const SectionHeader(title: 'Sold'),
        const SizedBox(height: AppSpace.s),
        if (sales.isEmpty)
          Text('No package sales in this period.', style: context.text.body)
        else
          BarList([
            for (final row in sales)
              (
                name: row['package_name'] as String? ?? 'Package',
                value: money((row['revenue'] as num? ?? 0).toDouble()),
                amount: (row['revenue'] as num? ?? 0).toDouble(),
                detail: 'Sold ${row['times_used'] == 1 ? 'once' : '${row['times_used']} times'}, '
                    'saved ${money((row['discount'] as num? ?? 0).toDouble())}',
                onTap: null,
              ),
          ]),
        if (expiringSoon.isNotEmpty || expired.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xl),
          const SectionHeader(title: 'Ending'),
          const SizedBox(height: AppSpace.s),
          AppCard(
            divided: true,
            children: [
              for (final (packages, label, color) in [
                (expiringSoon, 'Ends soon', context.colors.warning),
                (expired, 'Expired', context.colors.textSecondary),
              ])
                for (final p in packages)
                  AppRow(
                    title: p.name,
                    subtitle: 'Valid to ${AppFormatters.formatDate(DateTime.parse(p.expiryDate))}',
                    trailing: StatusLabel(label, Icons.schedule_rounded, color),
                  ),
            ],
          ),
        ],
        if (usage.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xl),
          const SectionHeader(title: 'Every Sale'),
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
