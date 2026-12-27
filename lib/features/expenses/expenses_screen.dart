import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/expense_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/visit_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  String? _startDate;
  String? _endDate;
  int? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    final range = DateRange.thisMonth();
    _startDate = range.start.toIso8601String();
    _endDate = range.endExclusive.toIso8601String();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final expenses = context.read<ExpenseProvider>();
      await expenses.loadCategories();
      await expenses.loadExpenses(
        startDate: _startDate,
        endDate: _endDate,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        title: Text(tr('Expenses')),
        actions: [
          IconButton(
            icon: const Icon(Icons.event_repeat_rounded),
            onPressed: () => context.push('/recurring-expenses'),
            tooltip: tr('Recurring Expenses'),
          ),
          IconButton(
            icon: const Icon(Icons.category_rounded),
            onPressed: () async {
              final expenses = context.read<ExpenseProvider>();
              await context.push('/expense-categories');
              await expenses.loadCategories();
            },
            tooltip: tr('Manage Categories'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Date range filter
          _buildFilters(),
          // Expenses list
          Expanded(
            child: Consumer<ExpenseProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading && provider.expenses.isEmpty) return const LoadingRows();
                if (provider.loadFailed) return LoadError(onRetry: provider.retry);
                final expenses = provider.expenses;
                final total = provider.totalExpenses;

                if (expenses.isEmpty) {
                  return EmptyState(
                    title: tr('No Expenses'),
                    subtitle: tr('Add one, or choose another period above.'),
                    icon: Icons.receipt_rounded,
                  );
                }
                final days = <String, List<Expense>>{};
                for (final e in expenses) {
                  days.putIfAbsent(e.expenseDate.substring(0, 10), () => []).add(e);
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    AppCard(children: [
                      Text(expenses.length == 1 ? tr('1 expense') : tr('{expenses} expenses',
                          {'expenses': expenses.length}),
                          style: context.text.body),
                      MainAmount(AppFormatters.formatCurrency(total)),
                    ]),
                    for (final MapEntry(key: day, value: ofDay) in days.entries) ...[
                      const SizedBox(height: AppSpace.l),
                      Text(AppFormatters.formatDate(DateTime.parse(day)), style: context.text.labelStrong),
                      const SizedBox(height: AppSpace.s),
                      AppCard(divided: true, children: [
                        for (final e in ofDay)
                          _ExpenseRow(
                            expense: e,
                            onEdit: () =>
                                context.push('/expense/${e.id}/edit').then((_) => _reload()),
                            onDelete: () => _deleteExpense(e),
                          ),
                      ]),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/expense/new').then((_) => _reload()),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('Add Expense')),
      ),
    );
  }

  Widget _buildFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateRangeSelector(
          onRangeSelected: (s, e, _) {
            setState(() { _startDate = s; _endDate = e; });
            _reload();
          },
        ),
        Consumer<ExpenseProvider>(
          builder: (context, provider, _) {
            if (provider.categories.isEmpty) return const SizedBox.shrink();
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                children: [
                  _filterChip(tr('All'), null, provider),
                  ...provider.categories.map((c) => _filterChip(c.name, c.id, provider)),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _filterChip(String label, int? id, ExpenseProvider provider) {
    final selected = _selectedCategoryId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          setState(() => _selectedCategoryId = id);
          _reload();
        },
      ),
    );
  }

  void _reload() {
    context.read<ExpenseProvider>().loadExpenses(
      startDate: _startDate,
      endDate: _endDate,
      categoryId: _selectedCategoryId,
    );
  }

  Future<void> _deleteExpense(Expense expense) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: tr('Delete Expense'),
      message: tr(
          expense.photoCount > 0
              ? '{description}, {amount}, will be removed for good, with the photos of its bill.'
              : '{description}, {amount}, will be removed for good.',
          {
            'description': expense.description,
            'amount': AppFormatters.formatCurrencyExact(expense.amount)
          }),
      confirmLabel: tr('Delete'),
      confirmColor: context.colors.error,
    );
    if (confirmed && mounted) {
      final provider = context.read<ExpenseProvider>();
      final deleted = await trySave(context, () => provider.deleteExpense(expense.id!),
          failure: tr('The expense could not be deleted. Please try again.'));
      if (!deleted || !mounted) return;
      showMessage(context, tr('Expense deleted'));
      await context.read<DashboardProvider>().loadDashboard();
    }
  }
}

class _ExpenseRow extends StatelessWidget {
  final Expense expense;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ExpenseRow({required this.expense, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onEdit,
        child: Row(
          children: [
            Expanded(
              child: AppRow(
                title: expense.description,
                subtitle: [
                  ?expense.categoryName,
                  expense.paymentMethod.label,
                  if (expense.photoCount > 0 && context.shows(AppFeature.photos))
                    expense.photoCount == 1 ? tr('1 photo') : tr('{photoCount} photos',
                        {'photoCount': expense.photoCount}),
                ].join(', '),
                trailing: Text(AppFormatters.formatCurrencyExact(expense.amount), style: context.text.row),
              ),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: tr('More for {description}', {'description': expense.description}),
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(value: onEdit, child: Text(tr('Edit'))),
                PopupMenuItem(value: onDelete, child: Text(tr('Delete'))),
              ],
            ),
          ],
        ),
      );
}
