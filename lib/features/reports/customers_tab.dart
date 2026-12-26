import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/app_feature.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';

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
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'New Customers',
                value: '${summary['new_customers'] ?? 0}',
                icon: Icons.person_add_rounded,
                color: AppColors.secondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                title: 'Returning',
                value: '${summary['returning_customers'] ?? 0}',
                icon: Icons.replay_rounded,
                color: AppColors.info,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (context.shows(AppFeature.reminders))
          ReportCard(
            radius: 12,
            child: ListTile(
              leading: const Icon(Icons.heart_broken_rounded, color: AppColors.primary),
              title: const Text('Lost Regular Customers'),
              subtitle: const Text('Who came regularly and has stopped'),
              trailing: const Icon(Icons.chevron_right, color: AppColors.textHint),
              onTap: () => context.push('/lost-customers'),
            ),
          ),
        const SizedBox(height: 16),
        SortChips(
          value: sort,
          options: const {
            'revenue': 'Highest Spending',
            'visits': 'Most Frequent',
            'pending': 'Pending Balance',
            'written_off': 'Written Off',
          },
          onChanged: onSortChanged,
        ),
        const SizedBox(height: 14),
        if (topCustomers.isEmpty)
          const EmptyState(
            title: 'No Data',
            subtitle: 'No visits in this period',
            icon: Icons.people_rounded,
          )
        else
          ...topCustomers.asMap().entries.map((e) {
            final c = e.value;
            final color = AppColors.chartColors[e.key % AppColors.chartColors.length];
            final pending = (c['pending'] as num? ?? 0).toDouble();
            final writtenOff = (c['written_off'] as num? ?? 0).toDouble();
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [color.withValues(alpha: 0.7), color]),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        '${e.key + 1}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${c['name']}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${c['visit_count']} visits • Last: ${c['last_visit'] != null ? AppFormatters.formatDate(DateTime.parse(c['last_visit'] as String)) : 'Never'}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textHint),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppFormatters.formatCurrency((c['collected'] as num? ?? 0).toDouble()),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                      ),
                      if (pending > 0)
                        Text(
                          'Pending: ${AppFormatters.formatCurrency(pending)}',
                          style: const TextStyle(fontSize: 10, color: AppColors.error),
                        ),
                      if (writtenOff > 0)
                        Text(
                          'W/off: ${AppFormatters.formatCurrency(writtenOff)}',
                          style: const TextStyle(fontSize: 10, color: AppColors.writtenOff),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
        if (topReferrers.isNotEmpty) ...[
          const SizedBox(height: 16),
          const SectionHeader(title: 'Top Referrers'),
          const SizedBox(height: 4),
          const Text(
            'Who referred the customers added in this period',
            style: TextStyle(fontSize: 12, color: AppColors.textHint),
          ),
          const SizedBox(height: 8),
          for (final r in topReferrers) SummaryLine('${r['name']}', '${r['referred']}'),
        ],
      ],
    );
  }
}
