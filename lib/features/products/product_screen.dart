import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/product.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import 'stock_dialogs.dart';

/// One product: how much is left, and everything that came in or went out.
class ProductScreen extends StatefulWidget {
  final int id;
  const ProductScreen({super.key, required this.id});

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> with LoadsData {
  final _dao = ProductDao();
  late Product _product;
  List<StockChange> _history = const [];

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async {
    _product = (await _dao.get(widget.id))!;
    _history = await _dao.getHistory(widget.id);
  }

  Future<void> _edit() async {
    await context.push('/product/${widget.id}/edit');
    if (mounted) await loadData(_load);
  }

  Future<void> _openBill(int id) async {
    await context.push('/visit/$id');
    if (mounted) await loadData(_load);
  }

  Future<void> _changed(Future<bool> saved) async {
    if (await saved && mounted) await loadData(_load);
  }

  @override
  Widget build(BuildContext context) {
    final showsExpenses = context.shows(AppFeature.expenses);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Product')),
        actions: [
          if (isReady)
            IconButton(
              icon: const Icon(Icons.edit_rounded),
              tooltip: tr('Edit Product'),
              onPressed: _edit,
            ),
        ],
      ),
      body: whenLoaded(() {
        final p = _product;
        return ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
          AppCard(children: [
            Text(p.name, style: context.text.heading),
            MainAmount(p.stockLabel, color: p.isLow ? context.colors.warning : null),
            const SizedBox(height: AppSpace.m),
            Figures([
              (tr('You pay'), p.cost > 0 ? AppFormatters.formatCurrency(p.cost) : tr('Not set')),
              (tr('Customer pays'), p.price > 0 ? AppFormatters.formatCurrency(p.price) : tr('Not for sale')),
              (tr('Warns at'), tr('{lowStock} left', {'lowStock': p.lowStock})),
            ]),
          ]),
          if (!p.isActive || p.isLow || p.stock < 0) ...[
            const SizedBox(height: AppSpace.m),
            Notice(
              !p.isActive
                  ? tr('This product is not in use.')
                  : p.stock < 0
                      ? tr('More went out than was entered. Count what you have and use Count Again.')
                      : tr('This product is running low.'),
              tone: p.isActive ? NoticeTone.warning : NoticeTone.info,
            ),
          ],
          const SizedBox(height: AppSpace.l),
          AppCard(divided: true, children: [
            AppRow(
              leading: Icon(Icons.add_rounded, color: context.colors.textSecondary),
              title: tr('Add Stock'),
              subtitle: tr('After buying more'),
              onTap: () => _changed(showAddStock(context, p, mentionExpense: showsExpenses)),
            ),
            if (p.stock > 0)
              AppRow(
                leading: Icon(Icons.remove_rounded, color: context.colors.textSecondary),
                title: tr('Take Out'),
                subtitle: tr('Used in the parlour, damaged or expired'),
                onTap: () => _changed(showTakeOut(context, p)),
              ),
            AppRow(
              leading: Icon(Icons.checklist_rounded, color: context.colors.textSecondary),
              title: tr('Count Again'),
              subtitle: tr('When the number here is wrong'),
              onTap: () => _changed(showCountStock(context, p)),
            ),
          ]),
          const SizedBox(height: AppSpace.xl),
          SectionHeader(title: tr('History')),
          const SizedBox(height: AppSpace.s),
          if (_history.isEmpty)
            AppCard(children: [Text(tr('Nothing came in or went out yet.'), style: context.text.body)])
          else
            AppCard(divided: true, children: [
              for (final c in _history)
                AppRow(
                  title: c.visitId == null ? c.type.label : tr('{type}, bill #{visitId}',
                      {'type': c.type.label, 'visitId': c.visitId}),
                  onTap: c.visitId == null ? null : () => _openBill(c.visitId!),
                  subtitle: [
                    tr('{day}, {left} left', {'day': c.day, 'left': c.left}),
                    ?c.note,
                  ].join('\n'),
                  trailing: Text(c.quantity > 0 ? '+${c.quantity}' : '${c.quantity}',
                      style: context.text.row),
                ),
            ]),
        ]);
      }),
    );
  }
}
