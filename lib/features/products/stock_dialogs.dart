import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/product.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/whole_number_field.dart';

/// These return true once the stock has changed.
Future<bool> showAddStock(BuildContext context, Product product, {required bool mentionExpense}) =>
    _ask(
      context,
      title: tr('Add Stock'),
      message: '${product.name}: ${product.stockLabel}.'
          '${mentionExpense ? ' ${tr('Add what you paid as an expense too.')}' : ''}',
      label: tr('How Many Came In *'),
      noteLabel: tr('Note (Optional)'),
      types: const [StockChangeType.bought],
      save: (type, quantity, note) =>
          ProductDao().changeStock(product.id!, type, quantity, note: note),
    );

Future<bool> showTakeOut(BuildContext context, Product product) => _ask(
      context,
      title: tr('Take Out'),
      message: tr('{product}: {stockLabel}. '
          'What you sell on a bill is taken out by itself.', {'product': product.name, 'stockLabel': product.stockLabel}),
      label: tr('How Many Went Out *'),
      noteLabel: tr('Note (Optional)'),
      max: product.stock,
      types: const [StockChangeType.used, StockChangeType.damaged],
      save: (type, quantity, note) =>
          ProductDao().changeStock(product.id!, type, -quantity, note: note),
    );

Future<bool> showCountStock(BuildContext context, Product product) => _ask(
      context,
      title: tr('Count Again'),
      message: tr('{product}: the app has {stock}. How many do you have?',
          {'product': product.name, 'stock': product.stock}),
      label: tr('How Many You Have *'),
      noteLabel: tr('Reason *'),
      allowZero: true,
      types: const [StockChangeType.counted],
      save: (_, quantity, note) => ProductDao().countStock(product.id!, quantity, note: note),
    );

Future<bool> _ask(
  BuildContext context, {
  required String title,
  required String message,
  required String label,
  required String noteLabel,
  required List<StockChangeType> types,
  required Future<void> Function(StockChangeType type, int quantity, String note) save,
  int? max,
  bool allowZero = false,
}) async {
  final formKey = GlobalKey<FormState>();
  final quantity = TextEditingController();
  var type = types.first;
  var note = '';
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(title),
        scrollable: true,
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message, style: ctx.text.body),
              const SizedBox(height: AppSpace.m),
              if (types.length > 1) ...[
                Wrap(spacing: AppSpace.s, children: [
                  for (final t in types)
                    ChoiceChip(
                      label: Text(t.label),
                      selected: t == type,
                      onSelected: (_) => setState(() => type = t),
                    ),
                ]),
                const SizedBox(height: AppSpace.m),
              ],
              WholeNumberField(
                controller: quantity,
                label: label,
                maxLength: 5,
                autofocus: true,
                validator: (v) {
                  final n = int.tryParse(v!);
                  if (n == null || (n == 0 && !allowZero)) return tr('Enter how many');
                  return max != null && n > max ? tr('Only {max} left', {'max': max}) : null;
                },
              ),
              const SizedBox(height: AppSpace.m),
              TextFormField(
                decoration: InputDecoration(labelText: noteLabel, counterText: ''),
                maxLength: 100,
                validator: (v) =>
                    noteLabel.endsWith('*') && v!.trim().isEmpty ? tr('Please enter a reason') : null,
                onChanged: (v) => note = v,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Back'))),
          DialogSaveButton(
            label: tr('Save'),
            result: true,
            onSave: () async {
              if (!formKey.currentState!.validate()) return false;
              await save(type, int.parse(quantity.text), note.trim());
              feelSaved();
              return true;
            },
          ),
        ],
      ),
    ),
  );
  return saved ?? false;
}
