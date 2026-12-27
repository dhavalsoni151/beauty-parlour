import 'package:flutter/material.dart';

import '../../core/database/migration_mapping.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import 'design.dart';

/// Shows what a restore or an update of old data brought in, and warns when the
/// totals changed on the way.
Future<void> showRestoredRecords(BuildContext context, String title, MigrationReport report) {
  final counts = [
    (tr('Customers'), report.customers),
    (tr('Services'), report.services),
    (tr('Packages'), report.packages),
    (tr('Appointments'), report.appointments),
    (tr('Visits'), report.visits),
    (tr('Payments'), report.payments),
    (tr('Expenses'), report.expenses),
  ];
  final totals = [
    (tr('Billed'), report.sourceVisitsTotal, report.migratedVisitsTotal),
    (tr('Collected'), report.sourcePaymentsTotal, report.migratedPaymentsTotal),
    (tr('Spent'), report.sourceExpensesTotal, report.migratedExpensesTotal),
  ];
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (label, count) in counts)
              if (count > 0) ValueRow(label, '$count'),
            for (final (label, before, after) in totals)
              if (before != 0 || after != 0)
                ValueRow(label, AppFormatters.formatCurrencyExact(after)),
            if (!report.financialMatches) ...[
              const SizedBox(height: AppSpace.m),
              Text(
                tr('The totals are not the same as before. Check your reports, and keep the old backup.'),
                style: ctx.text.body.copyWith(color: ctx.colors.error),
              ),
              for (final (label, before, _) in totals)
                if (before != 0)
                  ValueRow(tr('{total} before', {'total': label}),
                      AppFormatters.formatCurrencyExact(before)),
            ],
            for (final change in report.flagged)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s),
                child: Text(change, style: ctx.text.label),
              ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
    ),
  );
}
