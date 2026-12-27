import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/service_picker.dart';
import '../../shared/widgets/upi_payment_code.dart';
import '../../shared/widgets/whole_number_field.dart';
import 'prepaid_fields.dart';

/// Sells several sessions of one service to a customer, who can pay for them in
/// parts.
class SellPackageScreen extends StatefulWidget {
  final int customerId;
  const SellPackageScreen({super.key, required this.customerId});

  @override
  State<SellPackageScreen> createState() => _SellPackageScreenState();
}

class _SellPackageScreenState extends State<SellPackageScreen> with LoadsData {
  final _formKey = GlobalKey<FormState>();
  final _sessions = TextEditingController(text: '5');
  final _price = TextEditingController();
  final _paid = TextEditingController();
  Customer? _customer;
  Service? _service;
  DateTime _expiry = oneYearFrom(DateTime.now());
  late PaymentMethod _method = context.read<SettingsProvider>().defaultPaymentMethod;
  bool _isSaving = false;

  /// Until the price is typed, it follows the service and the sessions.
  bool _ownPrice = false;

  int get _count => int.tryParse(_sessions.text) ?? 0;
  double get _total => double.tryParse(_price.text) ?? 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) loadData(_load);
    });
  }

  @override
  void dispose() {
    for (final c in [_sessions, _price, _paid]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final categories = context.read<CategoryProvider>();
    final services = context.read<ServiceProvider>();
    final customers = context.read<CustomerProvider>();
    await categories.loadCategories();
    await services.loadServices();
    categories.throwIfLoadFailed();
    services.throwIfLoadFailed();
    _customer = await customers.getCustomer(widget.customerId);
  }

  void _suggestPrice() {
    if (!_ownPrice && _service != null && _count > 0) {
      _price.text = (_service!.defaultPrice * _count).toStringAsFixed(0);
    }
  }

  Future<void> _chooseService() async {
    final categories = context.read<CategoryProvider>().activeCategories;
    final services = context.read<ServiceProvider>().allServices.where((s) => s.isActive).toList();
    final chosen = await showAppSheet<Service>(
      context,
      title: tr('Which Service?'),
      builder: (sheet) => ServicePicker(
        categories: categories,
        services: services,
        chosen: const [],
        chosenLabel: '',
        rowBuilder: (service) => AppRow(
          title: service.name,
          subtitle: service.serviceTypeName,
          trailing: Text(AppFormatters.formatCurrency(service.defaultPrice),
              style: sheet.text.row),
          onTap: () => Navigator.pop(sheet, service),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    _service = chosen;
    try {
      final last = await PrepaidDao().getLastPackage(chosen.id!);
      if (last != null && !_ownPrice) {
        _sessions.text = '${last.sessions}';
        _price.text = last.price!.toStringAsFixed(0);
        _ownPrice = true;
      }
    } catch (e) {
      debugPrint('Finding the last package failed: $e'); // the usual price is suggested
    }
    if (mounted) setState(_suggestPrice);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;
    final service = _service;
    if (service == null) return showMessage(context, tr('Choose the service first.'));
    setState(() => _isSaving = true);
    var id = 0;
    final saved = await trySave(
      context,
      () async => id = await PrepaidDao().sellPackage(
        customerId: widget.customerId,
        serviceId: service.id!,
        serviceName: service.name,
        sessions: _count,
        price: _total,
        expiryDate: isoDate(_expiry),
        paid: double.tryParse(_paid.text) ?? 0,
        method: _method,
      ),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!saved) return;
    feelSaved();
    context.pushReplacement('/prepaid-package/$id');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Sell Prepaid Package'))),
        bottomNavigationBar: !isReady
            ? null
            : BottomActionBar(
                label: tr('Received now'),
                value: AppFormatters.formatCurrency(double.tryParse(_paid.text) ?? 0),
                button: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: Text(_isSaving ? tr('Saving...') : tr('Sell')),
                ),
              ),
        body: whenLoaded(() => Form(
              key: _formKey,
              child: ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
                Text(
                  tr('Several sessions of one service for {customer}. '
                  'Each is taken off when it is used on a bill.',
                      {'customer': _customer?.name ?? tr('the customer')}),
                  style: context.text.body,
                ),
                const SizedBox(height: AppSpace.l),
                AppCard(divided: true, children: [
                  AppRow(
                    title: _service?.name ?? tr('Choose the Service'),
                    subtitle: _service == null
                        ? null
                        : tr('Usually {defaultPrice}',
                            {'defaultPrice': AppFormatters.formatCurrency(_service!.defaultPrice)}),
                    onTap: _chooseService,
                  ),
                ]),
                const SizedBox(height: AppSpace.l),
                WholeNumberField(
                  controller: _sessions,
                  label: tr('Sessions *'),
                  maxLength: 3,
                  validator: (_) => _count < 1 ? tr('Enter 1 or more') : null,
                  onChanged: (_) => setState(_suggestPrice),
                ),
                const SizedBox(height: AppSpace.m),
                WholeNumberField(
                  controller: _price,
                  label: tr('Price for All *'),
                  isMoney: true,
                  helper: _count > 0 && _total >= _count
                      ? tr('About {total} a session',
                          {'total': AppFormatters.formatCurrency((_total / _count).floorToDouble())})
                      : null,
                  validator: (_) => _total < 1
                      ? tr('Enter the price')
                      : _total < _count
                          ? tr('Each session must be worth ₹1 or more')
                          : null,
                  onChanged: (_) => setState(() => _ownPrice = true),
                ),
                const SizedBox(height: AppSpace.m),
                ExpiryField(date: _expiry, onChanged: (d) => setState(() => _expiry = d)),
                const SizedBox(height: AppSpace.xl),
                SectionHeader(title: tr('Paid now')),
                const SizedBox(height: AppSpace.s),
                WholeNumberField(
                  controller: _paid,
                  label: tr('Amount Received'),
                  isMoney: true,
                  helper: tr('The rest can be paid later. Only sessions that are paid for can be used.'),
                  validator: (v) => (double.tryParse(v ?? '') ?? 0) > _total
                      ? tr('The most is {total}', {'total': AppFormatters.formatCurrency(_total)})
                      : null,
                  onChanged: (_) => setState(() {}),
                ),
                if (_total > 0) ...[
                  const SizedBox(height: AppSpace.s),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ActionChip(
                      label: Text(tr('Full {total}',
                          {'total': AppFormatters.formatCurrency(_total)})),
                      onPressed: () => setState(() => _paid.text = _price.text),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpace.m),
                MethodChips(method: _method, onChanged: (m) => setState(() => _method = m)),
                if (_method == PaymentMethod.upi) ...[
                  const SizedBox(height: AppSpace.m),
                  UpiPaymentCode(amount: double.tryParse(_paid.text) ?? 0, note: tr('Prepaid package')),
                ],
              ]),
            )),
      );
}
