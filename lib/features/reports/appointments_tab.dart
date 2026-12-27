import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import 'report_widgets.dart';

class AppointmentsTab extends StatelessWidget {
  final Map<String, dynamic> stats;

  const AppointmentsTab({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    int count(String key) => (stats[key] as num? ?? 0).toInt();
    String rate(String key) => '${((stats[key] as num? ?? 0) * 100).toStringAsFixed(1)}%';
    final total = count('total_appointments');
    if (total == 0) {
      return const EmptyState(
        title: 'Nothing to Show',
        subtitle: 'No appointments in this period. Choose another one above.',
        icon: Icons.event_rounded,
      );
    }
    BarItem bar(String name, String key) => (
          name: name,
          value: '${count(key)}',
          amount: count(key).toDouble(),
          detail: null,
          onTap: null,
        );
    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        ReportSummary(
          label: 'Appointments',
          value: '$total',
          sentence: '${count('completed_count')} completed, ${rate('completion_rate')} of all',
        ),
        const SizedBox(height: AppSpace.l),
        BarList([
          bar('Completed', 'completed_count'),
          bar('Still to come', 'pending_count'),
          bar('Missed', 'not_attended_count'),
          bar('Cancelled', 'cancelled_count'),
        ]),
        const SizedBox(height: AppSpace.l),
        AppCard(children: [
          ValueRow('Completed, leaving out those still to come', rate('resolved_completion_rate')),
          ValueRow('Cancelled', rate('cancellation_rate')),
        ]),
      ],
    );
  }
}
