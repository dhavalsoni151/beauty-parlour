import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/database/database.dart';
import '../../core/models/recurring_expense.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';

/// Adds or changes a recurring expense. Returns whether it was saved.
Future<bool> showRecurringExpenseDialog(
  BuildContext context,
  List<ExpenseCategory> categories, {
  RecurringExpense? existing,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _RecurringExpenseDialog(categories, existing),
    ) ??
    false;

/// Asks before recording the expense of [item] that is due. [similar] is one
/// that may be the same, entered by hand. Returns whether it was recorded.
Future<bool> showAddDueExpenseDialog(
  BuildContext context,
  RecurringExpense item, {
  Expense? similar,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _AddDueExpenseDialog(item, similar),
    ) ??
    false;

String _amountText(double amount) =>
    amount == amount.roundToDouble() ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2);

class _AmountField extends StatelessWidget {
  final TextEditingController controller;
  const _AmountField(this.controller);

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        decoration: const InputDecoration(labelText: 'Amount *', prefixText: '₹ '),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
        validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'Enter valid amount',
      );
}

class _MethodField extends StatelessWidget {
  final PaymentMethod value;
  final ValueChanged<PaymentMethod> onChanged;
  const _MethodField(this.value, this.onChanged);

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<PaymentMethod>(
        initialValue: value,
        decoration: const InputDecoration(labelText: 'Payment Method'),
        items: [
          for (final m in PaymentMethodX.all) DropdownMenuItem(value: m, child: Text(m.label)),
        ],
        onChanged: (m) => onChanged(m!),
      );
}

class _DateField extends StatelessWidget {
  final String label;
  final DateTime value;
  final DateTime last;
  final ValueChanged<DateTime> onChanged;
  const _DateField(
      {required this.label, required this.value, required this.last, required this.onChanged});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: value,
            firstDate: DateTime(2020),
            lastDate: last,
          );
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
              labelText: label, suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18)),
          child: Text(AppFormatters.formatDate(value)),
        ),
      );
}

class _RecurringExpenseDialog extends StatefulWidget {
  final List<ExpenseCategory> categories;
  final RecurringExpense? existing;
  const _RecurringExpenseDialog(this.categories, this.existing);

  @override
  State<_RecurringExpenseDialog> createState() => _RecurringExpenseDialogState();
}

class _RecurringExpenseDialogState extends State<_RecurringExpenseDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _old = widget.existing;
  late final _description = TextEditingController(text: _old?.description);
  late final _amount = TextEditingController(text: _old == null ? '' : _amountText(_old.amount));
  late int? _category = _old?.categoryId;
  late PaymentMethod _method = _old?.paymentMethod ?? PaymentMethod.cash;
  late ExpenseRepeat _repeat = _old?.repeat ?? ExpenseRepeat.monthly;
  late DateTime _next = _old?.nextDate ?? DateUtils.dateOnly(DateTime.now());

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<bool> _save() async {
    if (!_formKey.currentState!.validate()) return false;
    final old = _old;
    // The day it repeats on stays, unless the user chose another date.
    final sameDay = old != null && old.nextDate == _next && old.repeat == _repeat;
    await RecurringExpenseDao().save(RecurringExpense(
      id: old?.id,
      categoryId: _category!,
      description: _description.text.trim(),
      amount: double.parse(_amount.text),
      paymentMethod: _method,
      repeat: _repeat,
      startDate: sameDay ? old.startDate : _next,
      nextDate: _next,
    ));
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return AlertDialog(
      title: Text(_old == null ? 'Add Recurring Expense' : 'Edit Recurring Expense'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Description *', hintText: 'Shop rent'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category *'),
                items: [
                  for (final c in widget.categories)
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) => _category = v,
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              _AmountField(_amount),
              const SizedBox(height: 12),
              _MethodField(_method, (m) => _method = m),
              const SizedBox(height: 12),
              DropdownButtonFormField<ExpenseRepeat>(
                initialValue: _repeat,
                decoration: const InputDecoration(labelText: 'Repeats'),
                items: [
                  for (final r in ExpenseRepeat.values)
                    DropdownMenuItem(value: r, child: Text(r.label)),
                ],
                onChanged: (r) => _repeat = r!,
              ),
              const SizedBox(height: 12),
              _DateField(
                label: 'Next Date',
                value: _next,
                last: DateTime(now.year + 5),
                onChanged: (d) => setState(() => _next = d),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        DialogSaveButton(label: 'Save', onSave: _save, result: true),
      ],
    );
  }
}

class _AddDueExpenseDialog extends StatefulWidget {
  final RecurringExpense item;
  final Expense? similar;
  const _AddDueExpenseDialog(this.item, this.similar);

  @override
  State<_AddDueExpenseDialog> createState() => _AddDueExpenseDialogState();
}

class _AddDueExpenseDialogState extends State<_AddDueExpenseDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: _amountText(widget.item.amount));
  late PaymentMethod _method = widget.item.paymentMethod;
  late DateTime _date = widget.item.nextDate;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<bool> _save() async {
    if (!_formKey.currentState!.validate()) return false;
    final item = widget.item;
    await RecurringExpenseDao().add(
      item,
      Expense(
        expenseCategoryId: item.categoryId,
        expenseDate: isoDate(_date),
        description: item.description,
        amount: double.parse(_amount.text),
        paymentMethod: _method,
        createdDate: DateTime.now().toIso8601String(),
      ),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final similar = widget.similar;
    return AlertDialog(
      title: Text('Add ${widget.item.description}?'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (similar != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: AppColors.warningLight, borderRadius: BorderRadius.circular(AppRadius.medium)),
                  child: Text(
                    'You already recorded "${similar.description}" for '
                    '${AppFormatters.formatCurrencyExact(similar.amount)} on '
                    '${AppFormatters.formatDate(DateTime.parse(similar.expenseDate))}. '
                    'If it is the same expense, cancel this and tap Skip.',
                    style: AppText.body.copyWith(color: AppColors.textPrimary),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              _AmountField(_amount),
              const SizedBox(height: 12),
              _MethodField(_method, (m) => _method = m),
              const SizedBox(height: 12),
              _DateField(
                label: 'Date Paid',
                value: _date,
                last: DateTime.now(),
                onChanged: (d) => setState(() => _date = d),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        DialogSaveButton(label: 'Add Expense', onSave: _save, result: true),
      ],
    );
  }
}
