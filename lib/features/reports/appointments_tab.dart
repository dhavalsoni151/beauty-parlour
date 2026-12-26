import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';

class AppointmentsTab extends StatelessWidget {
  final Map<String, dynamic> stats;

  const AppointmentsTab({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final total = (stats['total_appointments'] as num? ?? 0).toInt();
    final pending = (stats['pending_count'] as num? ?? 0).toInt();
    final completed = (stats['completed_count'] as num? ?? 0).toInt();
    final notAttended = (stats['not_attended_count'] as num? ?? 0).toInt();
    final cancelled = (stats['cancelled_count'] as num? ?? 0).toInt();
    final completionRate = ((stats['completion_rate'] as num? ?? 0).toDouble() * 100);
    final resolvedRate = ((stats['resolved_completion_rate'] as num? ?? 0).toDouble() * 100);
    final cancellationRate = ((stats['cancellation_rate'] as num? ?? 0).toDouble() * 100);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'Total Appointments',
                value: '$total',
                icon: Icons.event_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                title: 'Pending',
                value: '$pending',
                icon: Icons.schedule_rounded,
                color: AppColors.warning,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'Completed',
                value: '$completed',
                icon: Icons.check_circle_rounded,
                color: AppColors.success,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                title: 'Cancelled',
                value: '$cancelled',
                icon: Icons.event_busy_rounded,
                color: AppColors.error,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        StatCard(
          title: 'Not Attended',
          value: '$notAttended',
          icon: Icons.person_off_rounded,
          color: AppColors.textSecondary,
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Appointment Summary',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              SummaryLine('Completion rate', '${completionRate.toStringAsFixed(1)}%'),
              SummaryLine('Resolved completion rate', '${resolvedRate.toStringAsFixed(1)}%'),
              SummaryLine('Cancellation rate', '${cancellationRate.toStringAsFixed(1)}%'),
            ],
          ),
        ),
      ],
    );
  }
}
