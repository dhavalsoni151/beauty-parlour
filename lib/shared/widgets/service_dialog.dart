import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/customer_models.dart';
import '../../core/providers/category_provider.dart';
import 'load_and_save.dart';

String get _typesNotLoaded => tr('The service types could not be loaded. Please try again.');

/// Adds a service, with [categoryId] and [typeId] chosen to begin with, or edits
/// [existing]. [brief] asks only for what a bill needs.
Future<void> showServiceDialog(
  BuildContext context, {
  Service? existing,
  int? categoryId,
  int? typeId,
  bool brief = false,
}) async {
  final catProvider = context.read<CategoryProvider>();
  final cats = catProvider.activeCategories;
  if (cats.isEmpty) {
    showMessage(context, tr('Add a category first, under Services'));
    return;
  }

  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final priceCtrl = TextEditingController(text: existing?.defaultPrice.toStringAsFixed(0) ?? '');
  final descCtrl = TextEditingController(text: existing?.description ?? '');
  final orderCtrl = TextEditingController(
    text: existing != null ? existing.displayOrder.toString() : '',
  );
  final returnCtrl = TextEditingController(text: existing?.returnAfterDays?.toString() ?? '');
  final durationCtrl = TextEditingController(text: existing?.durationMinutes?.toString() ?? '');
  int? selectedCategoryId = existing?.categoryId ??
      cats.firstWhere((c) => c.id == categoryId, orElse: () => cats.first).id;
  int? selectedTypeId = existing?.serviceTypeId;
  var types = <ServiceType>[];
  if (selectedCategoryId != null) {
    final loaded = await trySave(
      context,
      () async => types = await catProvider.getServiceTypesForCategory(selectedCategoryId!),
      failure: _typesNotLoaded,
    );
    if (!loaded) return;
    if (existing == null && types.any((t) => t.id == typeId)) selectedTypeId = typeId;
  }
  final formKey = GlobalKey<FormState>();
  final now = DateTime.now().toIso8601String();

  if (!context.mounted) return;
  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        // Load service types for the currently selected category.
        Future<void> reloadTypes(int categoryId) async {
          var loaded = <ServiceType>[];
          await trySave(
            ctx,
            () async => loaded = await catProvider.getServiceTypesForCategory(categoryId),
            failure: _typesNotLoaded,
          );
          // The dialog may be closed, or another category chosen since.
          if (!ctx.mounted || selectedCategoryId != categoryId) return;
          setDialogState(() {
            types = loaded;
            if (selectedTypeId != null && !types.any((t) => t.id == selectedTypeId)) {
              selectedTypeId = null;
            }
          });
        }

        return AlertDialog(
          title: Text(existing != null ? tr('Edit Service') : tr('New Service')),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: selectedCategoryId,
                    decoration: InputDecoration(labelText: tr('Category *')),
                    items: cats
                        .map((c) => DropdownMenuItem<int>(value: c.id!, child: Text(c.name)))
                        .toList(),
                    onChanged: (v) {
                      setDialogState(() {
                        selectedCategoryId = v;
                        selectedTypeId = null;
                        types = [];
                      });
                      if (v != null) reloadTypes(v);
                    },
                    validator: (v) => v == null ? tr('Required') : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    initialValue: selectedTypeId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: tr('Service Type (Optional)')),
                    items: [
                      DropdownMenuItem<int?>(
                        value: null,
                        child: Text(tr('None (directly under category)')),
                      ),
                      ...types.map((t) => DropdownMenuItem<int?>(value: t.id, child: Text(t.name))),
                    ],
                    onChanged: (v) => setDialogState(() => selectedTypeId = v),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: InputDecoration(labelText: tr('Service Name *')),
                    validator: (v) => v == null || v.trim().isEmpty ? tr('Required') : null,
                    autofocus: true,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: priceCtrl,
                    decoration: InputDecoration(
                      labelText: tr('Default Price (₹) *'),
                      prefixText: '₹ ',
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      if (v == null || v.isEmpty) return tr('Required');
                      final parsed = double.tryParse(v);
                      if (parsed == null) return tr('Enter a number');
                      if (parsed < 0) return tr('Must be >= 0');
                      return null;
                    },
                  ),
                  if (!brief) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descCtrl,
                      decoration: InputDecoration(labelText: tr('Description (Optional)')),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: orderCtrl,
                      decoration: InputDecoration(labelText: tr('Display Order (Optional)')),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: durationCtrl,
                      decoration: InputDecoration(
                        labelText: tr('Time Taken (Optional)'),
                        helperText: tr('Used to work out when an appointment ends.'),
                        helperMaxLines: 3,
                        suffixText: 'minutes',
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      validator: (v) => int.tryParse(v ?? '') == 0 ? tr('Must be 1 or more') : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: returnCtrl,
                      decoration: InputDecoration(
                        labelText: tr('Return After (Optional)'),
                        helperText: tr('When a customer usually needs it again. '
                            'Used to suggest who to remind.'),
                        helperMaxLines: 3,
                        suffixText: 'days',
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      validator: (v) => int.tryParse(v ?? '') == 0 ? tr('Must be 1 or more') : null,
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
            DialogSaveButton(
              label: existing != null ? tr('Save') : tr('Add'),
              onSave: () async {
                if (!formKey.currentState!.validate()) return false;
                final svc = Service(
                  id: existing?.id,
                  categoryId: selectedCategoryId!,
                  serviceTypeId: selectedTypeId,
                  name: nameCtrl.text.trim(),
                  defaultPrice: double.parse(priceCtrl.text),
                  description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                  createdDate: existing?.createdDate ?? now,
                  isActive: existing?.isActive ?? true,
                  displayOrder: int.tryParse(orderCtrl.text.trim()) ?? existing?.displayOrder ?? 0,
                  isFavorite: existing?.isFavorite ?? false,
                  returnAfterDays: int.tryParse(returnCtrl.text),
                  durationMinutes: int.tryParse(durationCtrl.text),
                );
                final provider = ctx.read<ServiceProvider>();
                if (existing != null) {
                  await provider.updateService(svc);
                } else {
                  await provider.addService(svc);
                }
                return true;
              },
            ),
          ],
        );
      },
    ),
  );
}
