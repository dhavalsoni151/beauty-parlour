import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../../core/models/customer_models.dart';
import '../../core/providers/customer_provider.dart';

/// Warns that [existing] already has the phone number being saved. Returns true
/// to use that customer, false to save anyway, or null to go back.
Future<bool?> showDuplicatePhoneDialog(BuildContext context, Customer existing,
    {required String useLabel}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Phone Number Already Used')),
      content: Text(tr(
          existing.isActive
              ? '{phone} belongs to {existing}.'
              : '{phone} belongs to {existing}, who is inactive.',
          {'phone': existing.phone, 'existing': existing.name})),
      actionsOverflowButtonSpacing: 4,
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Back'))),
        TextButton(
            onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Save Anyway'))),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(useLabel)),
      ],
    ),
  );
}

/// Lets the user choose one of [customers], or returns null.
Future<Customer?> showChooseCustomerDialog(BuildContext context, List<Customer> customers,
    {required String title}) {
  var query = '';
  final provider = context.read<CustomerProvider>();
  return showDialog<Customer>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final found = customers
            .where((c) =>
                c.name.toLowerCase().contains(query.toLowerCase()) ||
                (c.phone?.contains(query) ?? false))
            .toList();
        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 400,
            height: 360,
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                      hintText: tr('Search by name or phone'),
                      prefixIcon: const Icon(Icons.search_rounded)),
                  onChanged: (v) => setState(() => query = v),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: found.isEmpty
                      ? Center(child: Text(tr('No customers found')))
                      : ListView.builder(
                          itemCount: found.length,
                          itemBuilder: (_, i) {
                            final details = provider.detailsOf(found[i]);
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(found[i].name),
                              subtitle: details == null ? null : Text(details),
                              onTap: () => Navigator.pop(ctx, found[i]),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
          ],
        );
      },
    ),
  );
}

/// Adds a customer without leaving the current screen. Returns the customer to
/// use, which can be an existing one with the same phone number, or null if the
/// user cancelled. An inactive customer chosen this way is made active again.
///
/// [typed] is what was searched for: it becomes the name, or the phone number.
Future<Customer?> showNewCustomerDialog(BuildContext context, {String typed = ''}) =>
    showDialog<Customer>(context: context, builder: (_) => _NewCustomerDialog(typed.trim()));

class _NewCustomerDialog extends StatefulWidget {
  final String typed;
  const _NewCustomerDialog(this.typed);

  @override
  State<_NewCustomerDialog> createState() => _NewCustomerDialogState();
}

class _NewCustomerDialogState extends State<_NewCustomerDialog> {
  final _formKey = GlobalKey<FormState>();
  late final bool _isPhone = RegExp(r'^[\d\s+()-]+$').hasMatch(widget.typed);
  late var _name = _isPhone ? '' : widget.typed;
  late var _phone = _isPhone ? widget.typed : '';
  bool _isSaving = false;
  String? _error;

  Future<void> _create() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final customer = await _save();
      if (customer != null && mounted) Navigator.pop(context, customer);
    } catch (e) {
      debugPrint('Saving a customer failed: $e');
      _error = tr('The customer could not be saved. Please try again.');
    }
    if (mounted) setState(() => _isSaving = false);
  }

  Future<Customer?> _save() async {
    final provider = context.read<CustomerProvider>();
    final phone = _phone.trim();
    final existing = await provider.findByPhone(phone);
    if (existing != null) {
      if (!mounted) return null;
      final useExisting = await showDuplicatePhoneDialog(context, existing,
          useLabel: existing.isActive ? tr('Use This Customer') : tr('Reactivate and Use'));
      if (useExisting == null) return null;
      if (useExisting) {
        if (existing.isActive) return existing;
        await provider.setActive(existing.id!, true);
        return existing.copyWith(isActive: true);
      }
    }
    final customer = Customer(
      name: _name.trim(),
      phone: phone.isEmpty ? null : phone,
      createdDate: DateTime.now().toIso8601String(),
    );
    return customer.copyWith(id: await provider.addCustomer(customer));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('New Customer')),
      scrollable: true,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: tr('Name *')),
              autofocus: true,
              validator: (v) => v == null || v.trim().isEmpty ? tr('Required') : null,
              onChanged: (v) => _name = v,
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: _phone,
              decoration: InputDecoration(labelText: tr('Phone (Optional)')),
              keyboardType: TextInputType.phone,
              onChanged: (v) => _phone = v,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: context.text.body.copyWith(color: context.colors.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        ElevatedButton(onPressed: _isSaving ? null : _create, child: Text(tr('Create'))),
      ],
    );
  }
}
