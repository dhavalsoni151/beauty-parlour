import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';

class BirthdaysTab extends StatelessWidget {
  final List<Map<String, dynamic>> birthdays;

  const BirthdaysTab({super.key, required this.birthdays});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final todayMmdd =
        '${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (birthdays.isEmpty)
          const EmptyState(
            title: 'No Birthdays',
            subtitle: 'No customer birthdays this month',
            icon: Icons.cake_rounded,
          )
        else ...[
          const Text(
            'Birthdays This Month 🎂',
            style: AppText.row,
          ),
          const SizedBox(height: 12),
          ...birthdays.map((b) {
            final mmdd = b['mm_dd'] as String? ?? '';
            final isToday = mmdd == todayMmdd;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isToday ? AppColors.primaryContainer : Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.medium),
                border: Border.all(color: isToday ? AppColors.primary : AppColors.divider),
              ),
              child: Row(
                children: [
                  const Text('🎂', style: AppText.title),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${b['name']}',
                          style: AppText.row.copyWith(color: isToday ? AppColors.primary : AppColors.textPrimary),
                        ),
                        if (b['phone'] != null && b['phone'].toString().isNotEmpty)
                          Text(
                            '${b['phone']}',
                            style: AppText.label,
                          ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatMmdd(mmdd),
                        style: AppText.row.copyWith(color: isToday ? AppColors.primary : AppColors.textSecondary),
                      ),
                      if (isToday)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(AppRadius.small),
                          ),
                          child: Text(
                            'TODAY',
                            style: AppText.labelStrong.copyWith(color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  String _formatMmdd(String mmdd) {
    final parts = mmdd.split('-');
    if (parts.length != 2) return mmdd;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = int.tryParse(parts[0]) ?? 1;
    return '${parts[1]} ${months[month - 1]}';
  }
}
