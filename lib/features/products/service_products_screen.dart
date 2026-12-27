import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/database/database.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/product.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../visits/new_visit/bill_products.dart';

/// Which products a service uses, and what they cost each time.
class ServiceProductsScreen extends StatefulWidget {
  final int serviceId;
  const ServiceProductsScreen({super.key, required this.serviceId});

  @override
  State<ServiceProductsScreen> createState() => _ServiceProductsScreenState();
}

class _ServiceProductsScreenState extends State<ServiceProductsScreen> with LoadsData {
  final _dao = ProductDao();
  late Service _service;
  List<({Product product, double amount})> _used = const [];
  List<Product> _products = const [];

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async {
    _service = (await ServiceDao().get(widget.serviceId))!;
    _used = await _dao.getUsedBy(widget.serviceId);
    _products = await _dao.getAll(activeOnly: true);
  }

  Future<void> _add() async {
    final used = {for (final u in _used) u.product.id};
    final others = [for (final p in _products) if (!used.contains(p.id)) p];
    if (others.isEmpty) {
      return showMessage(context, 'Add a product first, under More and Products.');
    }
    final chosen = await showChooseProductSheet(context, others, forSale: false);
    if (chosen != null && mounted) await _askAmount(chosen, null);
  }

  Future<void> _askAmount(Product product, double? amount) async {
    var text = amount == null ? '' : plainNumber(amount);
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(product.name),
        scrollable: true,
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: text,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d{0,5}\.?\d{0,2}')),
            ],
            decoration: InputDecoration(
              labelText: 'Used Each Time *',
              suffixText: product.packSize == null ? 'packs' : product.unit.label,
              helperText: product.packSize == null
                  ? 'Such as 0.1 for a tenth of a pack. To enter ml or g, edit the product and '
                      'say how much is in one.'
                  : 'One has ${product.amountLabel(product.packSize!)}',
              helperMaxLines: 4,
            ),
            validator: (v) => (double.tryParse(v!) ?? 0) <= 0 ? 'Enter how much' : null,
            onChanged: (v) => text = v,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
          DialogSaveButton(
            label: 'Save',
            result: true,
            onSave: () async {
              if (!formKey.currentState!.validate()) return false;
              await _dao.setUse(widget.serviceId, product.id!, double.parse(text));
              return true;
            },
          ),
        ],
      ),
    );
    if (saved == true && mounted) await loadData(_load);
  }

  Future<void> _remove(Product product) => saveAndReload(
      () => _dao.setUse(widget.serviceId, product.id!, 0), '${product.name} removed', _load);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Products Used')),
        floatingActionButton: !isReady
            ? null
            : FloatingActionButton.extended(
                onPressed: _add,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Product'),
              ),
        body: whenLoaded(() {
          // Whole rupees, so that the three figures add up.
          final cost = _used
              .fold(0.0, (sum, u) => sum + u.product.costOf(u.amount))
              .roundToDouble();
          final price = _service.defaultPrice;
          const money = AppFormatters.formatCurrency;
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.l, AppSpace.l, 96),
            children: [
              AppCard(children: [
                Text(_service.name, style: context.text.heading),
                const SizedBox(height: AppSpace.m),
                Figures([
                  ('Price', money(price)),
                  ('Product cost', money(cost)),
                  ('Left', '${price < cost ? '- ' : ''}${money((price - cost).abs())}'),
                ]),
              ]),
              const SizedBox(height: AppSpace.xl),
              if (_used.isEmpty)
                const EmptyState(
                  title: 'No Products Set',
                  subtitle: 'Add what this service uses each time, to see what it really earns.',
                  icon: Icons.inventory_2_rounded,
                )
              else
                AppCard(divided: true, children: [
                  for (final u in _used)
                    InkWell(
                      onTap: () => _askAmount(u.product, u.amount),
                      child: AppRow(
                        title: u.product.name,
                        subtitle: '${u.product.amountLabel(u.amount)}, '
                            '${money(u.product.costOf(u.amount))}',
                        trailing: IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          tooltip: 'Remove ${u.product.name}',
                          onPressed: () => _remove(u.product),
                        ),
                      ),
                    ),
                ]),
              const SizedBox(height: AppSpace.m),
              Text(
                'Each new bill keeps the cost of that day. The stock does not change: take a pack '
                'out when it is used up.',
                style: context.text.label,
              ),
            ],
          );
        }),
      );
}
