import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/database/database.dart';
import '../../core/models/coupon.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bill_math.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';

class CouponsScreen extends StatefulWidget {
  const CouponsScreen({super.key});

  @override
  State<CouponsScreen> createState() => _CouponsScreenState();
}

class _CouponsScreenState extends State<CouponsScreen> with LoadsData {
  List<Coupon> _coupons = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => loadData(() async => _coupons = await CouponDao().getAll());

  Future<void> _edit([Coupon? coupon]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog.fullscreen(child: _CouponForm(coupon)),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _delete(Coupon coupon) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Delete Coupon?',
      message: '${coupon.code} will be removed.',
      confirmLabel: 'Delete',
      confirmColor: context.colors.error,
    );
    if (!confirmed || !mounted) return;
    if (await trySave(context, () => CouponDao().delete(coupon.id!)) && mounted) await _load();
  }

  String _describe(Coupon c) {
    String date(String d) => AppFormatters.formatDate(DateTime.parse(d));
    final today = isoDate(DateTime.now());
    return [
      '${c.offer}${c.minBill > 0 ? ' on bills from ${AppFormatters.formatCurrency(c.minBill)}' : ''}',
      '${date(c.startDate)} to ${date(c.expiryDate)}'
          '${c.expiryDate.compareTo(today) < 0 ? ' (ended)' : ''}',
      'Used ${c.used}${c.usageLimit == null ? '' : ' of ${c.usageLimit}'}'
          '${c.isActive ? '' : ' • Inactive'}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(title: const Text('Coupons')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _edit,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add Coupon'),
        ),
        body: whenLoaded(() => _coupons.isEmpty
            ? const EmptyState(
                title: 'No Coupons',
                subtitle: 'Create a code that gives a discount on a bill.',
                icon: Icons.local_offer_rounded,
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  AppCard(divided: true, children: [
                    for (final c in _coupons)
                      InkWell(
                        onTap: () => _edit(c),
                        child: AppRow(
                          title: c.code,
                          subtitle: _describe(c),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline_rounded),
                            tooltip: 'Delete ${c.code}',
                            onPressed: () => _delete(c),
                          ),
                        ),
                      ),
                  ]),
                ],
              )),
      );
}

class _CouponForm extends StatefulWidget {
  final Coupon? coupon;
  const _CouponForm(this.coupon);

  @override
  State<_CouponForm> createState() => _CouponFormState();
}

class _CouponFormState extends State<_CouponForm> {
  final _formKey = GlobalKey<FormState>();
  late final _old = widget.coupon;
  late final _code = TextEditingController(text: _old?.code);
  late final _value = TextEditingController(text: _number(_old?.value));
  late final _minBill = TextEditingController(text: _number(_old?.minBill));
  late final _limit = TextEditingController(text: _old?.usageLimit?.toString());
  late DiscountType _type = _old?.type ?? DiscountType.percent;
  late bool _isActive = _old?.isActive ?? true;
  late DateTimeRange _range = _old == null
      ? DateTimeRange(
          start: DateUtils.dateOnly(DateTime.now()),
          end: DateUtils.addDaysToDate(DateUtils.dateOnly(DateTime.now()), 30))
      : DateTimeRange(start: DateTime.parse(_old.startDate), end: DateTime.parse(_old.expiryDate));
  bool _isSaving = false;

  static String _number(double? v) =>
      v == null || v == 0 ? '' : v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

  @override
  void dispose() {
    for (final c in [_code, _value, _minBill, _limit]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDates() async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _range,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _range = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    final saved = await trySave(
      context,
      () => CouponDao().save(Coupon(
        id: _old?.id,
        code: Coupon.normalise(_code.text),
        type: _type,
        value: double.parse(_value.text),
        startDate: isoDate(_range.start),
        expiryDate: isoDate(_range.end),
        minBill: double.tryParse(_minBill.text) ?? 0,
        usageLimit: int.tryParse(_limit.text),
        isActive: _isActive,
        createdDate: _old?.createdDate ?? DateTime.now().toIso8601String(),
      )),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (saved) Navigator.pop(context, true);
  }

  Widget _wholeNumber(TextEditingController controller, String label, String helper,
          {String? prefix, String? Function(String?)? validator}) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextFormField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(7),
          ],
          decoration: InputDecoration(labelText: label, helperText: helper, prefixText: prefix),
          validator: validator,
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(title: Text(_old == null ? 'New Coupon' : 'Edit Coupon')),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                  LengthLimitingTextInputFormatter(20),
                ],
                decoration: const InputDecoration(
                    labelText: 'Code *', helperText: 'Letters and numbers, such as DIWALI10'),
                validator: (v) => (v ?? '').isEmpty ? 'Enter a code' : null,
              ),
              const SizedBox(height: 16),
              SegmentedButton<DiscountType>(
                segments: const [
                  ButtonSegment(value: DiscountType.percent, label: Text('Percent')),
                  ButtonSegment(value: DiscountType.fixed, label: Text('Rupees')),
                ],
                selected: {_type},
                onSelectionChanged: (choice) => setState(() {
                  _type = choice.first;
                  _value.clear();
                }),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _value,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  if (_type == DiscountType.percent)
                    percentInputFormatter
                  else
                    FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: InputDecoration(
                    labelText: 'Discount *',
                    prefixText: _type == DiscountType.fixed ? '₹' : null,
                    suffixText: _type == DiscountType.percent ? '%' : null),
                validator: (v) =>
                    (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Enter a discount above 0' : null,
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDates,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Valid',
                    suffixIcon: Icon(Icons.date_range_rounded, size: 18),
                  ),
                  child: Text('${AppFormatters.formatDate(_range.start)} to '
                      '${AppFormatters.formatDate(_range.end)}'),
                ),
              ),
              _wholeNumber(_minBill, 'Minimum Bill (Optional)', 'Before the discount',
                  prefix: '₹'),
              _wholeNumber(_limit, 'Usage Limit (Optional)', 'How many bills can use it',
                  validator: (v) => int.tryParse(v ?? '') == 0 ? 'Must be 1 or more' : null),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
              ),
            ],
          ),
        ),
        bottomNavigationBar: BottomActionBar(
          button: ElevatedButton(
            onPressed: _isSaving ? null : _save,
            child: Text(_isSaving ? 'Saving...' : 'Save'),
          ),
        ),
      );
}
