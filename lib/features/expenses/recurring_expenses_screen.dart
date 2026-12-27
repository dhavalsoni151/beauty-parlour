import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/recurring_expense.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import 'recurring_expense_dialogs.dart';
import '../../shared/widgets/design.dart';

/// Expenses that come back, such as rent.
class RecurringExpensesScreen extends StatefulWidget {
  const RecurringExpensesScreen({super.key});

  @override
  State<RecurringExpensesScreen> createState() => _RecurringExpensesScreenState();
}

class _RecurringExpensesScreenState extends State<RecurringExpensesScreen> with LoadsData {
  List<RecurringExpense> _items = [];
  List<ExpenseCategory> _categories = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => loadData(() async {
        _categories = await ExpenseDao().getCategories(activeOnly: false);
        _items = await RecurringExpenseDao().getAll();
      });

  Future<void> _edit([RecurringExpense? item]) async {
    final offered = [
      for (final c in _categories)
        if (c.isActive || c.id == item?.categoryId) c,
    ];
    if (offered.isEmpty) {
      showMessage(context, tr('Add an expense category first, from the Expenses screen.'));
      return;
    }
    final saved = await showRecurringExpenseDialog(context, offered, existing: item);
    if (saved && mounted) await _load();
  }

  Future<void> _delete(RecurringExpense item) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: tr('Delete Recurring Expense'),
      message: tr('You will no longer be asked to add "{description}". '
          'Expenses already added are kept.', {'description': item.description}),
      confirmLabel: tr('Delete'),
      confirmColor: context.colors.error,
    );
    if (!confirmed || !mounted) return;
    final deleted = await trySave(context, () => RecurringExpenseDao().delete(item.id!),
        failure: tr('It could not be deleted. Please try again.'));
    if (deleted && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(title: Text(tr('Recurring Expenses'))),
        body: whenLoaded(() => _items.isEmpty
            ? EmptyState(
                title: tr('No Recurring Expenses'),
                subtitle: tr('Add rent, salaries or bills. The home screen asks you when each is due.'),
                icon: Icons.event_repeat_rounded,
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                children: [
                  AppCard(divided: true, children: [
                    for (final item in _items)
                      InkWell(
                        onTap: () => _edit(item),
                        child: AppRow(
                          title: item.description,
                          subtitle: tr('{amount}, '
                              '{categoryName}\n{repeat}, next on '
                              '{nextDate}', {'amount': AppFormatters.formatCurrencyExact(item.amount), 'categoryName': item.categoryName, 'repeat': item.repeat.label, 'nextDate': AppFormatters.formatDate(item.nextDate)}),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline_rounded),
                            tooltip: tr('Delete {description}', {'description': item.description}),
                            onPressed: () => _delete(item),
                          ),
                        ),
                      ),
                  ]),
                ],
              )),
        floatingActionButton: !isReady
            ? null
            : FloatingActionButton.extended(
                onPressed: _edit,
                icon: const Icon(Icons.add_rounded),
                label: Text(tr('Add')),
              ),
      );
}
