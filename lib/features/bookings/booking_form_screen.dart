import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/booking.dart';
import '../../core/models/customer_models.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/customer_dialogs.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

/// Adds a bridal booking, or changes the name and notes of one. Its events are
/// added afterwards, on the booking.
class BookingFormScreen extends StatefulWidget {
  final int? bookingId;
  final int? customerId;
  const BookingFormScreen({super.key, this.bookingId, this.customerId});

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> with LoadsData {
  static List<String> get _names => [tr('Wedding'), tr('Engagement'), tr('Reception'), tr('Anniversary')];

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(text: tr('Wedding'));
  final _notes = TextEditingController();
  Booking? _old;
  Customer? _customer;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) loadData(_load);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final customers = context.read<CustomerProvider>();
    await customers.loadCustomers();
    customers.throwIfLoadFailed();
    if (widget.bookingId case final id?) {
      final old = _old = await BookingDao().get(id);
      if (old == null) throw StateError('Booking not found');
      _name.text = old.name;
      _notes.text = old.notes ?? '';
    }
    final customerId = _old?.customerId ?? widget.customerId;
    if (customerId != null) _customer = await customers.getCustomer(customerId);
  }

  Future<void> _chooseCustomer() async {
    final chosen = await showChooseCustomerDialog(
        context, context.read<CustomerProvider>().allCustomers,
        title: tr('Choose Customer'));
    if (chosen != null && mounted) setState(() => _customer = chosen);
  }

  Future<void> _newCustomer() async {
    final created = await showNewCustomerDialog(context);
    if (created != null && mounted) setState(() => _customer = created);
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    final customer = _customer;
    if (customer == null) return showMessage(context, tr('Please choose a customer.'));
    setState(() => _isSaving = true);
    var id = 0;
    final notes = _notes.text.trim();
    final saved = await trySave(
      context,
      () async => id = await BookingDao().save(Booking(
        id: _old?.id,
        customerId: customer.id!,
        name: _name.text.trim(),
        notes: notes.isEmpty ? null : notes,
        createdDate: _old?.createdDate ?? DateTime.now().toIso8601String(),
      )),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!saved) return;
    feelSaved();
    _old == null ? context.pushReplacement('/bridal-booking/$id') : context.pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.bookingId == null ? tr('New Bridal Booking') : tr('Edit Bridal Booking'))),
        bottomNavigationBar: !isReady
            ? null
            : BottomActionBar(
                button: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: Text(_isSaving ? tr('Saving...') : tr('Save Booking')),
                ),
              ),
        body: whenLoaded(() => Form(
              key: _formKey,
              child: ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
                AppCard(divided: true, children: [
                  AppRow(
                    leading: _customer == null
                        ? Icon(Icons.person_search_rounded, color: context.colors.textSecondary)
                        : InitialsAvatar(_customer!.name),
                    title: _customer?.name ?? tr('Choose Customer'),
                    subtitle: _customer == null
                        ? null
                        : context.watch<CustomerProvider>().detailsOf(_customer!),
                    onTap: _old == null ? _chooseCustomer : null,
                  ),
                  if (_customer == null)
                    AppRow(
                      leading:
                          Icon(Icons.person_add_alt_rounded, color: context.colors.textSecondary),
                      title: tr('New Customer'),
                      onTap: _newCustomer,
                    ),
                ]),
                const SizedBox(height: AppSpace.l),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 40,
                  decoration: InputDecoration(labelText: tr('Occasion *'), counterText: ''),
                  validator: (v) => v!.trim().isEmpty ? tr('Enter the occasion') : null,
                ),
                const SizedBox(height: AppSpace.s),
                Wrap(spacing: AppSpace.s, children: [
                  for (final name in _names)
                    ActionChip(
                        label: Text(name), onPressed: () => setState(() => _name.text = name)),
                ]),
                const SizedBox(height: AppSpace.m),
                TextFormField(
                  controller: _notes,
                  minLines: 2,
                  maxLines: 5,
                  decoration: InputDecoration(labelText: tr('Notes (Optional)')),
                ),
              ]),
            )),
      );
}
