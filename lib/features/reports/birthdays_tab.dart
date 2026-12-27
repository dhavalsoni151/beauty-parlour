import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';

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
          const SectionHeader(title: 'Birthdays This Month'),
          const SizedBox(height: AppSpace.s),
          AppCard(
            divided: true,
            children: [
              for (final b in birthdays)
                AppRow(
                  title: '${b['name']}',
                  subtitle: (b['phone'] as String? ?? '').isEmpty ? null : '${b['phone']}',
                  trailing: b['mm_dd'] == todayMmdd
                      ? StatusLabel('Today', Icons.cake_rounded, context.brandColor)
                      : Text(_formatMmdd(b['mm_dd'] as String? ?? ''), style: context.text.row),
                  onTap: () => context.push('/customer/${b['id']}/profile'),
                ),
            ],
          ),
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
