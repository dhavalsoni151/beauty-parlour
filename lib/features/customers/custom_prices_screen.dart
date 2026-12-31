import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/customer_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

class CustomPricesScreen extends StatefulWidget {
  final int? customerId;
  final int? groupId;

  const CustomPricesScreen.customer(this.customerId, {super.key})
    : groupId = null;
  const CustomPricesScreen.group(this.groupId, {super.key}) : customerId = null;

  @override
  State<CustomPricesScreen> createState() => _CustomPricesScreenState();
}

class _CustomPricesScreenState extends State<CustomPricesScreen>
    with LoadsData {
  List<Service> _services = const [];
  Map<int, int> _prices = const {};

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async {
    _services = await ServiceDao().getServices(activeOnly: true);
    final dao = CustomPriceDao();
    _prices = widget.customerId != null
        ? await dao.getCustomerPrices(widget.customerId!)
        : await dao.getGroupPrices(widget.groupId!);
  }

  Future<void> _edit(Service service) async {
    final chosen = await showDialog<({int? price})>(
      context: context,
      builder: (_) => _PriceDialog(service, _prices[service.id!]),
    );
    // Closed without choosing: the price stays as it was.
    if (chosen == null || !mounted) return;
    final price = chosen.price;
    final dao = CustomPriceDao();
    final saved = await trySave(context, () async {
      if (widget.customerId case final customerId?) {
        price == null
            ? await dao.deleteCustomerPrice(customerId, service.id!)
            : await dao.saveCustomerPrice(
                customerId: customerId,
                serviceId: service.id!,
                customPrice: price,
              );
      } else {
        price == null
            ? await dao.deleteGroupPrice(widget.groupId!, service.id!)
            : await dao.saveGroupPrice(
                groupId: widget.groupId!,
                serviceId: service.id!,
                customPrice: price,
              );
      }
    });
    if (!saved || !mounted) return;
    setState(() {
      _prices = {..._prices}..remove(service.id);
      if (price != null) _prices[service.id!] = price;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.customerId != null
        ? tr('Customer Prices')
        : tr('Group Prices');
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: whenLoaded(
        () => _services.isEmpty
            ? EmptyState(
                title: tr('No Services Yet'),
                subtitle: tr('Add a service before setting a price.'),
                icon: Icons.spa_rounded,
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.l,
                  AppSpace.l,
                  AppSpace.l,
                  AppSpace.xl,
                ),
                children: [
                  AppCard(
                    divided: true,
                    children: [
                      for (final service in _services)
                        AppRow(
                          title: service.name,
                          subtitle: tr('Normal price: {price}', {
                            'price': AppFormatters.formatCurrency(
                              service.defaultPrice,
                            ),
                          }),
                          trailing: Text(
                            _prices.containsKey(service.id)
                                ? AppFormatters.formatCurrency(
                                    _prices[service.id!]!.toDouble(),
                                  )
                                : tr('Use normal'),
                            style: context.text.row,
                          ),
                          onTap: () => _edit(service),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

/// Asks for the special price of [service]. Closes with the new price, with a
/// null price to remove it, or with nothing when it was only closed.
class _PriceDialog extends StatefulWidget {
  final Service service;
  final int? price;
  const _PriceDialog(this.service, this.price);

  @override
  State<_PriceDialog> createState() => _PriceDialogState();
}

class _PriceDialogState extends State<_PriceDialog> {
  late final _price = TextEditingController(text: widget.price?.toString());
  String? _error;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  void _save() {
    final price = int.tryParse(_price.text.trim());
    if (price == null || price < 0) {
      setState(
        () => _error = tr('Enter a whole rupee amount of 0 or more.'),
      );
      return;
    }
    Navigator.pop(context, (price: price));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Price for {service}', {'service': widget.service.name})),
    content: TextField(
      controller: _price,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: tr('Price'),
        prefixText: '₹ ',
        errorText: _error,
        errorMaxLines: 2,
        helperText: tr('Normal price: {price}', {
          'price': AppFormatters.formatCurrency(widget.service.defaultPrice),
        }),
      ),
    ),
    actions: [
      if (widget.price != null)
        TextButton(
          onPressed: () => Navigator.pop(context, (price: null)),
          child: Text(tr('Remove')),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr('Cancel')),
      ),
      ElevatedButton(onPressed: _save, child: Text(tr('Save'))),
    ],
  );
}
