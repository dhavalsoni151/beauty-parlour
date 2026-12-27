import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/product.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/design.dart';
import '../bill_draft.dart';

/// Lets the user choose something to sell. Null if they went back.
Future<Product?> showChooseProductSheet(
  BuildContext context,
  List<Product> products, {

  /// Whether to leave out those that are only used in the parlour.
  bool forSale = true,
}) =>
    showAppSheet<Product>(
      context,
      title: tr('Add a Product'),
      builder: (_) => _ProductList([
        for (final p in products)
          if (p.isActive && (!forSale || p.price > 0)) p,
      ], showPrice: forSale),
    );

class _ProductList extends StatefulWidget {
  final List<Product> products;
  final bool showPrice;
  const _ProductList(this.products, {required this.showPrice});

  @override
  State<_ProductList> createState() => _ProductListState();
}

class _ProductListState extends State<_ProductList> {
  /// Fewer than this are seen at a glance.
  static const _searchFrom = 8;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final found = [
      for (final p in widget.products)
        if (p.name.toLowerCase().contains(_query.trim().toLowerCase())) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.products.length >= _searchFrom) ...[
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: tr('Search products'),
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: AppSpace.m),
        ],
        if (found.isEmpty)
          Text(tr('No product matches "{query}".',
              {'query': _query.trim()}), style: context.text.body)
        else
          AppCard(
            divided: true,
            children: [
              for (final p in found)
                AppRow(
                  title: p.name,
                  subtitle: p.stockLabel,
                  trailing: widget.showPrice
                      ? Text(AppFormatters.formatCurrency(p.price), style: context.text.row)
                      : null,
                  onTap: () => Navigator.pop(context, p),
                ),
            ],
          ),
      ],
    );
  }
}

/// The products on [bill], and how many of each.
class BillProductsCard extends StatelessWidget {
  final BillDraft bill;
  final List<Product> products;

  /// Called after [bill] was changed.
  final VoidCallback onChanged;
  const BillProductsCard({
    super.key,
    required this.bill,
    required this.products,
    required this.onChanged,
  });

  Widget _row(BuildContext context, BillProduct p) {
    void change(int quantity) {
      bill.setQuantity(p, quantity);
      onChanged();
    }

    final inStock = (products.where((s) => s.id == p.id).firstOrNull?.stock ?? 0) + p.taken;
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(p.name, style: context.text.row),
        Text(
          p.quantity > 1
              ? '${p.quantity} × ${AppFormatters.formatCurrency(p.price)} = '
                    '${AppFormatters.formatCurrency(p.total)}'
              : AppFormatters.formatCurrency(p.price),
          style: context.text.label,
        ),
        if (p.quantity > inStock)
          Text(
            tr('The app has only {value} in stock', {'value': inStock < 0 ? 0 : inStock}),
            style: context.text.label.copyWith(color: context.colors.warning),
          ),
      ],
    );
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(p.quantity > 1 ? Icons.remove_rounded : Icons.close_rounded, size: 20),
          tooltip: p.quantity > 1 ? tr('One {p} Fewer', {'p': p.name}) : tr('Remove {p}',
              {'p': p.name}),
          onPressed: () => change(p.quantity - 1),
        ),
        Text('${p.quantity}', style: context.text.row),
        IconButton(
          icon: const Icon(Icons.add_rounded, size: 20),
          tooltip: tr('One More {p}', {'p': p.name}),
          onPressed: () => change(p.quantity + 1),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.xs, AppSpace.s),
      child: BesideOrBelow(name, buttons),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(tr('Products'), style: context.text.heading),
      const SizedBox(height: AppSpace.s),
      AppCard(divided: true, children: [for (final p in bill.products) _row(context, p)]),
    ],
  );
}
