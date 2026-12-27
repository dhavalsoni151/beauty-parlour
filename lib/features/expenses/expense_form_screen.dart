import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/expense_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/photo.dart';
import '../../core/models/visit_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/photos.dart';
import 'bill_photos.dart';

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
  List<Photo> _photos = [];

  /// The id of the expense once it is saved, so that trying again after a photo
  /// couldn't be kept doesn't add it twice.
  int? _id;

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
    if (widget.expenseId case final id?) {
      _loadExpense();
      _photos = await PhotoDao().getForExpense(id);
    }
  }

  void _loadExpense() {
    // Load from list
    final list = context.read<ExpenseProvider>().expenses;
    _existing = list.firstWhere((e) => e.id == widget.expenseId, orElse: () => throw Exception('not found'));
    if (_existing != null) {
      _id = _existing!.id;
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
    PhotoDao.deleteFiles(_photos.where((p) => p.id == null));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(title: Text(widget.expenseId != null ? tr('Edit Expense') : tr('Add Expense'))),
      bottomNavigationBar: !isReady
          ? null
          : BottomActionBar(
              button: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: Text(widget.expenseId != null ? tr('Save Changes') : tr('Add Expense')),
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
                    decoration: InputDecoration(labelText: tr('Amount *'), prefixText: '₹ '),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                    ],
                    validator: (v) =>
                        (double.tryParse(v ?? '') ?? 0) > 0 ? null : tr('Enter valid amount'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(labelText: tr('Description *')),
                    validator: (v) => v == null || v.trim().isEmpty ? tr('Required') : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: _categoryId,
                    decoration: InputDecoration(labelText: tr('Category *')),
                    items: cats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                    onChanged: (v) => setState(() => _categoryId = v),
                    validator: (v) => v == null ? tr('Required') : null,
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: tr('Date Paid'),
                        suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                      ),
                      child: Text(AppFormatters.formatDate(_date)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<PaymentMethod>(
                    isExpanded: true,
                    initialValue: _paymentMethod,
                    decoration: InputDecoration(labelText: tr('Payment Method')),
                    items: PaymentMethodX.all.map((m) =>
                      DropdownMenuItem(value: m, child: Text(m.label))).toList(),
                    onChanged: (m) => setState(() => _paymentMethod = m!),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesCtrl,
                    decoration: InputDecoration(
                      labelText: tr('Notes (Optional)'),
                    ),
                    maxLines: 2,
                  ),
                ]),
                if (context.shows(AppFeature.photos)) ...[
                  const SizedBox(height: AppSpace.m),
                  BillPhotos(
                    _photos,
                    onAdd: _isSaving ? null : _addPhoto,
                    onDeleted: (photo) => setState(() => _photos.remove(photo)),
                  ),
                ],
              ],
            ),
          );
        },
      )),
    );
  }

  /// The photo is kept with the expense when that is saved.
  Future<void> _addPhoto() => addPhoto(context, title: tr('Bill Photo'), keep: (picture) async {
        final own = await picture
            .rename('${picture.path}_${DateTime.now().microsecondsSinceEpoch}.jpg');
        if (mounted) {
          setState(() => _photos.add(Photo.unsavedBill(own)));
        } else {
          await own.delete();
        }
      });

  Future<void> _keepPhotos(int expenseId) async {
    for (final photo in [..._photos.where((p) => p.id == null)]) {
      await PhotoDao().addToExpense(expenseId, photo.file);
      _photos.remove(photo);
      await PhotoDao().delete(photo);
    }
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
        id: _id,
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
      final saved = await trySave(context, () async {
        if (_id != null) {
          await provider.updateExpense(expense);
        } else {
          _id = await provider.addExpense(expense);
        }
        await _keepPhotos(_id!);
      }, failure: tr('The expense could not be saved. Please try again.'));
      if (!saved) return;
      messenger.say(_existing != null
          ? tr('Expense saved')
          : tr('{amount} expense added',
              {'amount': AppFormatters.formatCurrencyExact(expense.amount)}));
      feelSaved();
      await dashboard.loadDashboard();
      if (mounted) context.pop();
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
