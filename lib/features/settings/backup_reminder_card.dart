import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/providers/customer_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';

/// Home screen prompt shown when there is data and no recent backup.
class BackupReminderCard extends StatelessWidget {
  const BackupReminderCard({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final hasData = context.watch<CustomerProvider>().allCustomers.isNotEmpty ||
        context.watch<VisitProvider>().visits.isNotEmpty;
    if (!hasData || !settings.isBackupDue()) return const SizedBox.shrink();

    final last = settings.lastBackupAt;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      decoration: BoxDecoration(
        color: AppColors.warningLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Back up your data',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            '${last == null ? 'You have not made a backup yet.' : 'Your last backup was on ${AppFormatters.formatDate(last)}.'} '
            'Your data is only on this phone, so keep a copy somewhere else.',
            style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: settings.snoozeBackupReminder,
                child: const Text('Later'),
              ),
              TextButton(
                onPressed: () => context.push('/backup-restore'),
                child: const Text('Back Up'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
