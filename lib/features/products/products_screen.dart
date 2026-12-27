import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/product.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

/// What the parlour sells and uses, those running low first.
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> with LoadsData {
  List<Product> _products = const [];

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async => _products = await ProductDao().getAll();

  Future<void> _show(String location) async {
    await context.push(location);
    if (mounted) await loadData(_load);
  }

  List<Widget> _section(String title, Iterable<Product> found) => [
        if (found.isNotEmpty) ...[
          SectionHeader(title: title),
          const SizedBox(height: AppSpace.s),
          AppCard(divided: true, children: [
            for (final p in found)
              AppRow(
                title: p.name,
                subtitle: p.price > 0 ? AppFormatters.formatCurrency(p.price) : tr('Not for sale'),
                trailing: Text(p.stockLabel,
                    style: context.text.row
                        .copyWith(color: p.isLow ? context.colors.warning : null)),
                onTap: () => _show('/product/${p.id}'),
              ),
          ]),
          const SizedBox(height: AppSpace.xl),
        ],
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Products'))),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _show('/product/new'),
          icon: const Icon(Icons.add_rounded),
          label: Text(tr('Add Product')),
        ),
        body: whenLoaded(() {
          if (_products.isEmpty) {
            return EmptyState(
              title: tr('No Products Yet'),
              subtitle: tr('Add what you sell or use, such as shampoo or hair colour, '
                  'to see how much is left.'),
              icon: Icons.inventory_2_rounded,
            );
          }
          final active = _products.where((p) => p.isActive);
          final worth = active.fold(0.0, (sum, p) => sum + (p.stock > 0 ? p.stock * p.cost : 0));
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.l, AppSpace.l, 96),
            children: [
              AppCard(children: [
                Figures([
                  (tr('Products'), '${active.length}'),
                  (tr('Running low'), '${active.where((p) => p.isLow).length}'),
                  (tr('Worth at cost'), AppFormatters.formatCurrency(worth)),
                ]),
              ]),
              const SizedBox(height: AppSpace.xl),
              ..._section(tr('Running low'), active.where((p) => p.isLow)),
              ..._section(tr('In stock'), active.where((p) => !p.isLow)),
              ..._section(tr('Not in use'), _products.where((p) => !p.isActive)),
            ],
          );
        }),
      );
}
