import 'package:flutter/material.dart';

import '../../core/database/database.dart';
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Add an expense category first, from the Expenses screen.')));
      return;
    }
    final saved = await showRecurringExpenseDialog(context, offered, existing: item);
    if (saved && mounted) await _load();
  }

  Future<void> _delete(RecurringExpense item) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Delete Recurring Expense',
      message: 'You will no longer be asked to add "${item.description}". '
          'Expenses already added are kept.',
      confirmLabel: 'Delete',
      confirmColor: AppColors.error,
    );
    if (!confirmed || !mounted) return;
    final deleted = await trySave(context, () => RecurringExpenseDao().delete(item.id!),
        failure: 'It could not be deleted. Please try again.');
    if (deleted && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Recurring Expenses')),
        body: whenLoaded(() => _items.isEmpty
            ? const EmptyState(
                title: 'No Recurring Expenses',
                subtitle: 'Add rent, salaries or bills. The home screen asks you when each is due.',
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
                          subtitle: '${AppFormatters.formatCurrencyExact(item.amount)}, '
                              '${item.categoryName}\n${item.repeat.label}, next on '
                              '${AppFormatters.formatDate(item.nextDate)}',
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline_rounded),
                            tooltip: 'Delete ${item.description}',
                            onPressed: () => _delete(item),
                          ),
                        ),
                      ),
                  ]),
                ],
              )),
        floatingActionButton: isLoading || loadFailed
            ? null
            : FloatingActionButton.extended(
                onPressed: _edit,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add'),
              ),
      );
}
