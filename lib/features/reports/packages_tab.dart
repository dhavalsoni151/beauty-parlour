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
    final expiringSoon = expiry['expiringSoon'] ?? const <Package>[];
    final expired = expiry['expired'] ?? const <Package>[];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Package Discount Report
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'Normal Value',
                value: AppFormatters.formatCurrency(normalValue),
                icon: Icons.receipt_long_rounded,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                title: 'Package Revenue',
                value: AppFormatters.formatCurrency(revenue),
                icon: Icons.account_balance_wallet_rounded,
                color: context.brandColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        StatCard(
          title: 'Package Discount Given',
          value: AppFormatters.formatCurrency(discount),
          icon: Icons.percent_rounded,
          color: AppColors.success,
        ),
        const SizedBox(height: 16),

        // Package Sales
        const Text(
          'Package Sales',
          style: AppText.heading,
        ),
        const SizedBox(height: 8),
        if (sales.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No package sales in this range.',
              style: AppText.label,
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.medium),
              border: Border.all(color: AppColors.divider),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              children: sales.map((row) {
                final used = (row['times_used'] as num? ?? 0).toInt();
                final normal = (row['normal_value'] as num? ?? 0).toDouble();
                final rev = (row['revenue'] as num? ?? 0).toDouble();
                final disc = (row['discount'] as num? ?? 0).toDouble();
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              row['package_name'] as String? ?? 'Package',
                              style: AppText.row,
                            ),
                          ),
                          Text(
                            '×$used',
                            style: AppText.label,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ValueRow('Normal Value', AppFormatters.formatCurrency(normal)),
                      ValueRow('Revenue', AppFormatters.formatCurrency(rev)),
                      ValueRow('Discount', AppFormatters.formatCurrency(disc)),
                      const Divider(height: 16),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        const SizedBox(height: 16),

        // Package Expiry Report
        const Text(
          'Package Expiry',
          style: AppText.heading,
        ),
        const SizedBox(height: 8),
        if (expiringSoon.isEmpty && expired.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No packages expiring soon or expired.',
              style: AppText.label,
            ),
          )
        else ...[
          ...expiringSoon.map(
            (p) => _PackageExpiryTile(package: p, label: 'Expiring Soon', color: AppColors.warning),
          ),
          ...expired.map(
            (p) => _PackageExpiryTile(package: p, label: 'Expired', color: AppColors.error),
          ),
        ],
        const SizedBox(height: 16),

        // Package Usage Report
        const Text(
          'Package Usage',
          style: AppText.heading,
        ),
        const SizedBox(height: 8),
        if (usage.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No package usage yet.',
              style: AppText.label,
            ),
          )
        else
          ReportCard(
            radius: 16,
            child: Column(
              children: usage.map((row) {
                final date = DateTime.tryParse(row['visit_date'] as String? ?? '');
                return ListTile(
                  dense: true,
                  title: Text(
                    row['customer_name'] as String? ?? '',
                    style: AppText.row,
                  ),
                  subtitle: Text(
                    '${row['package_name']} · ${date != null ? AppFormatters.formatDate(date) : ''}',
                    style: AppText.label,
                  ),
                  trailing: Text(
                    AppFormatters.formatCurrency((row['amount'] as num? ?? 0).toDouble()),
                    style: AppText.row.copyWith(color: context.brandColor),
                  ),
                  onTap: () => context.push('/visit/${row['visit_id']}'),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}

class _PackageExpiryTile extends StatelessWidget {
  final Package package;
  final String label;
  final Color color;
  const _PackageExpiryTile({required this.package, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.card_giftcard_rounded, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              package.name,
              style: AppText.row,
            ),
          ),
          Text(
            '$label · ${package.expiryDate}',
            style: AppText.labelStrong.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
