import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/expense_provider.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/models/visit_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';

class ExpenseFormScreen extends StatefulWidget {
  final int? expenseId;
  const ExpenseFormScreen({super.key, this.expenseId});

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> with LoadsData {
  final _formKey = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  int? _categoryId;
  DateTime _date = DateTime.now();
  PaymentMethod _paymentMethod = PaymentMethod.cash;
  bool _isSaving = false;
  Expense? _existing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) loadData(_fetch);
    });
  }

  Future<void> _fetch() async {
    final provider = context.read<ExpenseProvider>();
    await provider.loadCategories();
    provider.throwIfLoadFailed();
    if (widget.expenseId != null) _loadExpense();
  }

  void _loadExpense() {
    // Load from list
    final list = context.read<ExpenseProvider>().expenses;
    _existing = list.firstWhere((e) => e.id == widget.expenseId, orElse: () => throw Exception('not found'));
    if (_existing != null) {
      _descCtrl.text = _existing!.description;
      _amountCtrl.text = _existing!.amount.toStringAsFixed(2).replaceFirst('.00', '');
      _notesCtrl.text = _existing!.notes ?? '';
      _categoryId = _existing!.expenseCategoryId;
      _date = DateTime.parse(_existing!.expenseDate);
      _paymentMethod = _existing!.paymentMethod;
    }
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(title: Text(widget.expenseId != null ? 'Edit Expense' : 'Add Expense')),
      bottomNavigationBar: !isReady
          ? null
          : BottomActionBar(
              button: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: Text(widget.expenseId != null ? 'Save Changes' : 'Add Expense'),
              ),
            ),
      body: whenLoaded(() => Consumer<ExpenseProvider>(
        builder: (context, provider, _) {
          final cats = provider.categories;
          if (_categoryId == null && cats.isNotEmpty) {
            _categoryId = cats.first.id;
          }
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(children: [
                  TextFormField(
                    controller: _amountCtrl,
                    decoration: const InputDecoration(labelText: 'Amount *', prefixText: '₹ '),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                    ],
                    validator: (v) =>
                        (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'Enter valid amount',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Description *'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: _categoryId,
                    decoration: const InputDecoration(labelText: 'Category *'),
                    items: cats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                    onChanged: (v) => setState(() => _categoryId = v),
                    validator: (v) => v == null ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Date Paid',
                        suffixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                      ),
                      child: Text(AppFormatters.formatDate(_date)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<PaymentMethod>(
                    isExpanded: true,
                    initialValue: _paymentMethod,
                    decoration: const InputDecoration(labelText: 'Payment Method'),
                    items: PaymentMethodX.all.map((m) =>
                      DropdownMenuItem(value: m, child: Text(m.label))).toList(),
                    onChanged: (m) => setState(() => _paymentMethod = m!),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Notes (Optional)',
                    ),
                    maxLines: 2,
                  ),
                ]),
              ],
            ),
          );
        },
      )),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final now = DateTime.now().toIso8601String();
      final expense = Expense(
        id: _existing?.id,
        expenseCategoryId: _categoryId!,
        expenseDate: _date.toIso8601String().substring(0, 10),
        description: _descCtrl.text.trim(),
        amount: double.parse(_amountCtrl.text),
        paymentMethod: _paymentMethod,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        createdDate: _existing?.createdDate ?? now,
      );
      final provider = context.read<ExpenseProvider>();
      final dashboard = context.read<DashboardProvider>();
      final messenger = ScaffoldMessenger.of(context);
      final saved = await trySave(
          context,
          () => _existing != null
              ? provider.updateExpense(expense)
              : provider.addExpense(expense),
          failure: 'The expense could not be saved. Please try again.');
      if (!saved) return;
      messenger.say(_existing != null
          ? 'Expense saved'
          : '${AppFormatters.formatCurrencyExact(expense.amount)} expense added');
      feelSaved();
      await dashboard.loadDashboard();
      if (mounted) context.pop();
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
