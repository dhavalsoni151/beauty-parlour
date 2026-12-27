import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/upi_payment_code.dart';
import '../../shared/widgets/whole_number_field.dart';
import 'prepaid_fields.dart';

/// Sells a gift voucher, to a customer or to anyone else by name.
class SellVoucherScreen extends StatefulWidget {
  final int? customerId;
  const SellVoucherScreen({super.key, this.customerId});

  @override
  State<SellVoucherScreen> createState() => _SellVoucherScreenState();
}

class _SellVoucherScreenState extends State<SellVoucherScreen> with LoadsData {
  static const _values = [500, 1000, 2000, 5000];

  final _formKey = GlobalKey<FormState>();
  final _value = TextEditingController();
  final _buyer = TextEditingController();
  Customer? _customer;
  DateTime _expiry = oneYearFrom(DateTime.now());
  late PaymentMethod _method = context.read<SettingsProvider>().defaultPaymentMethod;
  bool _isSaving = false;

  double get _amount => double.tryParse(_value.text) ?? 0;

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  @override
  void dispose() {
    _value.dispose();
    _buyer.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = widget.customerId;
    if (id != null) _customer = await context.read<CustomerProvider>().getCustomer(id);
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    var id = 0;
    final buyer = _buyer.text.trim();
    final saved = await trySave(
      context,
      () async => id = await PrepaidDao().sellVoucher(
        value: _amount,
        expiryDate: isoDate(_expiry),
        method: _method,
        customerId: _customer?.id,
        buyer: buyer.isEmpty ? null : buyer,
      ),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!saved) return;
    feelSaved();
    context.pushReplacement('/voucher/$id');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Sell Gift Voucher'))),
        bottomNavigationBar: !isReady
            ? null
            : BottomActionBar(
                label: tr('Received now'),
                value: AppFormatters.formatCurrency(_amount),
                button: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: Text(_isSaving ? tr('Saving...') : tr('Sell')),
                ),
              ),
        body: whenLoaded(() => Form(
              key: _formKey,
              child: ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
                Text(tr('Whoever has its code can use it, in one visit or several.'),
                    style: context.text.body),
                const SizedBox(height: AppSpace.l),
                WholeNumberField(
                  controller: _value,
                  label: tr('Value *'),
                  isMoney: true,
                  validator: (_) => _amount < 1 ? tr('Enter the value') : null,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: AppSpace.s),
                Wrap(spacing: AppSpace.s, children: [
                  for (final value in _values)
                    ActionChip(
                      label: Text(AppFormatters.formatCurrency(value.toDouble())),
                      onPressed: () => setState(() => _value.text = '$value'),
                    ),
                ]),
                const SizedBox(height: AppSpace.m),
                if (_customer case final customer?)
                  ValueRow(tr('Bought by'), customer.name)
                else
                  TextFormField(
                    controller: _buyer,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 60,
                    decoration: InputDecoration(
                        labelText: tr('Bought By (Optional)'), counterText: ''),
                  ),
                const SizedBox(height: AppSpace.m),
                ExpiryField(date: _expiry, onChanged: (d) => setState(() => _expiry = d)),
                const SizedBox(height: AppSpace.xl),
                SectionHeader(title: tr('How is it paid?')),
                const SizedBox(height: AppSpace.s),
                MethodChips(method: _method, onChanged: (m) => setState(() => _method = m)),
                if (_method == PaymentMethod.upi) ...[
                  const SizedBox(height: AppSpace.m),
                  UpiPaymentCode(amount: _amount, note: tr('Gift voucher')),
                ],
              ]),
            )),
      );
}
