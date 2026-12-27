import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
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
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
      decoration: BoxDecoration(
        color: context.colors.warningTint,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: context.colors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('Back up your data'),
            style: context.text.heading,
          ),
          const SizedBox(height: 4),
          Text(
            '${last == null ? tr('You have not made a backup yet.') : tr('Your last backup was on {last}.', {'last': AppFormatters.formatDate(last)})} '
            '${tr('Your data is only on this phone, so keep a copy somewhere else.')}',
            style: context.text.body.copyWith(color: context.colors.textPrimary),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: settings.snoozeBackupReminder,
                child: Text(tr('Later')),
              ),
              TextButton(
                onPressed: () => context.push('/backup-restore'),
                child: Text(tr('Back Up')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
