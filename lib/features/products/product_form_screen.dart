import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/product.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/bill_math.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/whole_number_field.dart';

/// Adds a product, or changes the details of one. Stock is only asked for a new
/// one; afterwards it changes on the product's own screen, so it has a history.
class ProductFormScreen extends StatefulWidget {
  final int? id;
  const ProductFormScreen({super.key, this.id});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> with LoadsData {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _cost = TextEditingController();
  final _price = TextEditingController();
  final _stock = TextEditingController();
  final _low = TextEditingController(text: '2');
  final _size = TextEditingController();
  final _gst = TextEditingController();
  var _unit = ProductUnit.ml;
  Product? _old;
  bool _isActive = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  @override
  void dispose() {
    for (final c in [_name, _cost, _price, _stock, _low, _size, _gst]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.id == null) return;
    final old = _old = await ProductDao().get(widget.id!);
    if (old == null) throw StateError('Product not found');
    String money(double v) => v == 0 ? '' : v.toStringAsFixed(0);
    _name.text = old.name;
    _cost.text = money(old.cost);
    _price.text = money(old.price);
    _low.text = '${old.lowStock}';
    _isActive = old.isActive;
    if (old.packSize != null) _size.text = plainNumber(old.packSize!);
    _unit = old.unit;
    if (old.gstRate != null) _gst.text = plainNumber(old.gstRate!);
  }

  double? get _packSize => switch (double.tryParse(_size.text)) {
        final size? when size > 0 => size,
        _ => null,
      };

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    var id = 0;
    final saved = await trySave(
      context,
      () async => id = await ProductDao().save(
        Product(
          id: _old?.id,
          name: _name.text.trim(),
          cost: double.tryParse(_cost.text) ?? 0,
          price: double.tryParse(_price.text) ?? 0,
          lowStock: int.tryParse(_low.text) ?? 0,
          isActive: _isActive,
          packSize: _packSize,
          unit: _unit,
          gstRate: double.tryParse(_gst.text),
          createdDate: _old?.createdDate ?? DateTime.now().toIso8601String(),
        ),
        openingStock: int.tryParse(_stock.text) ?? 0,
      ),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!saved) return;
    feelSaved();
    _old == null ? context.pushReplacement('/product/$id') : context.pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.id == null ? tr('New Product') : tr('Edit Product'))),
        bottomNavigationBar: !isReady
            ? null
            : BottomActionBar(
                button: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: Text(_isSaving ? tr('Saving...') : tr('Save Product')),
                ),
              ),
        body: whenLoaded(() => Form(
              key: _formKey,
              child: ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 60,
                  decoration: InputDecoration(
                    labelText: tr('Name *'),
                    helperText: tr('With its size, such as Rose Shampoo 200 ml'),
                    counterText: '',
                  ),
                  validator: (v) => v!.trim().isEmpty ? tr('Enter the name') : null,
                ),
                const SizedBox(height: AppSpace.m),
                WholeNumberField(
                    controller: _cost, label: tr('You Pay for One'), isMoney: true),
                const SizedBox(height: AppSpace.m),
                WholeNumberField(
                  controller: _price,
                  label: tr('Customer Pays for One'),
                  helper: tr('Leave it empty if you only use it in the parlour'),
                  isMoney: true,
                ),
                if (context.watch<SettingsProvider>().gst case final gst when gst.isOn) ...[
                  const SizedBox(height: AppSpace.m),
                  TextFormField(
                    controller: _gst,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [percentInputFormatter],
                    decoration: InputDecoration(
                      labelText: tr('GST in the Price'),
                      suffixText: '%',
                      helperText: tr('Leave it empty for your usual {productRate}%',
                          {'productRate': plainNumber(gst.productRate)}),
                    ),
                  ),
                ],
                if (_old == null) ...[
                  const SizedBox(height: AppSpace.m),
                  WholeNumberField(
                      controller: _stock, label: tr('How Many You Have Now'), maxLength: 5),
                ],
                const SizedBox(height: AppSpace.m),
                WholeNumberField(
                  controller: _low,
                  label: tr('Warn When This Many Are Left'),
                  maxLength: 5,
                ),
                const SizedBox(height: AppSpace.m),
                WholeNumberField(
                  controller: _size,
                  label: tr('How Much Is in One (Optional)'),
                  helper: tr('Such as 500 ml. Needed to work out what a service uses.'),
                  maxLength: 5,
                  onChanged: (_) => setState(() {}),
                ),
                if (_packSize != null)
                  Wrap(spacing: AppSpace.s, children: [
                    for (final u in ProductUnit.values)
                      ChoiceChip(
                        label: Text(u.label),
                        selected: u == _unit,
                        onSelected: (_) => setState(() => _unit = u),
                      ),
                  ]),
                if (_old != null) ...[
                  const SizedBox(height: AppSpace.m),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(tr('In Use')),
                    subtitle: Text(tr('Turn off when you no longer sell or use it')),
                    value: _isActive,
                    onChanged: (v) => setState(() => _isActive = v),
                  ),
                ],
              ]),
            )),
      );
}
