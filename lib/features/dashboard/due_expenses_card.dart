import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/recurring_expense.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../expenses/recurring_expense_dialogs.dart';

/// Home screen card that asks about recurring expenses as they fall due. It
/// takes no space when there are none.
class DueExpensesCard extends StatefulWidget {
  /// The list is loaded again whenever this is another object.
  final Object? loadedWith;
  const DueExpensesCard({super.key, this.loadedWith});

  @override
  State<DueExpensesCard> createState() => _DueExpensesCardState();
}

class _DueExpensesCardState extends State<DueExpensesCard> with LoadsData {
  List<RecurringExpense> _due = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(DueExpensesCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.loadedWith, widget.loadedWith)) _load();
  }

  Future<void> _load() =>
      loadData(() async => _due = await RecurringExpenseDao().getAll(dueBy: DateTime.now()));

  Future<void> _add(RecurringExpense item) async {
    final dashboard = context.read<DashboardProvider>();
    var added = false;
    await trySave(context, () async {
      final similar = await RecurringExpenseDao().findSimilar(item);
      if (mounted) added = await showAddDueExpenseDialog(context, item, similar: similar);
    }, failure: tr('Something went wrong. Please try again.'));
    if (!added || !mounted) return;
    await _load();
    await dashboard.loadDashboard();
  }

  Future<void> _skip(RecurringExpense item) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: tr('Skip This Expense'),
      message: tr('"{description}" due on {nextDate} will not '
          'be recorded. You will be asked again on {followingDate}.', {'description': item.description, 'nextDate': AppFormatters.formatDate(item.nextDate), 'followingDate': AppFormatters.formatDate(item.followingDate)}),
      confirmLabel: tr('Skip'),
    );
    if (!confirmed || !mounted) return;
    await trySave(context, () => RecurringExpenseDao().skip(item),
        failure: tr('It could not be skipped. Please try again.'));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (!loadFailed && _due.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: context.colors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_repeat_rounded, color: context.colors.warning),
              const SizedBox(width: 8),
              Text(tr('Expenses Due'),
                  style: context.text.heading),
            ],
          ),
          const SizedBox(height: 4),
          if (loadFailed)
            RetryRow(onRetry: retryLoad)
          else
            for (final item in _due)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.description,
                            style: context.text.row),
                        Text(
                            tr('{amount}, due '
                            '{nextDate}', {'amount': AppFormatters.formatCurrencyExact(item.amount), 'nextDate': AppFormatters.formatDate(item.nextDate)}),
                            style: context.text.label),
                      ],
                    ),
                  ),
                  TextButton(onPressed: () => _skip(item), child: Text(tr('Skip'))),
                  TextButton(onPressed: () => _add(item), child: Text(tr('Add'))),
                ],
              ),
        ],
      ),
    );
  }
}
