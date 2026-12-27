import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/category_provider.dart';
import '../../core/models/customer_models.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/service_dialog.dart';
import 'service_row.dart';
import '../../shared/widgets/design.dart';

/// The services of one category, under their service types.
class ServiceTypesScreen extends StatefulWidget {
  final int categoryId;
  const ServiceTypesScreen({super.key, required this.categoryId});

  @override
  State<ServiceTypesScreen> createState() => _ServiceTypesScreenState();
}

class _ServiceTypesScreenState extends State<ServiceTypesScreen> with LoadsData {
  Category? _category;
  List<ServiceType> _types = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() => loadData(_fetch);

  Future<void> _fetch() async {
    final catProvider = context.read<CategoryProvider>();
    final services = context.read<ServiceProvider>();
    if (catProvider.categories.isEmpty) {
      await catProvider.loadCategories();
      catProvider.throwIfLoadFailed();
    }
    _category = catProvider.categories
        .where((c) => c.id == widget.categoryId)
        .cast<Category?>()
        .firstWhere((c) => c != null, orElse: () => null);
    _types = await catProvider.loadServiceTypes(widget.categoryId);
    await services.loadServices();
    services.throwIfLoadFailed();
  }

  void _addService([ServiceType? type]) =>
      showServiceDialog(context, categoryId: widget.categoryId, typeId: type?.id);

  @override
  Widget build(BuildContext context) {
    final services = context
        .watch<ServiceProvider>()
        .allServices
        .where((s) => s.categoryId == widget.categoryId)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(_category?.name ?? tr('Services')),
        actions: [
          TextButton(onPressed: _showTypeDialog, child: Text(tr('Add Type'))),
        ],
      ),
      body: whenLoaded(() => services.isEmpty && _types.isEmpty
          ? EmptyState(
              title: tr('No Services Yet'),
              subtitle: tr('Add a service. To group services, such as under "Rica Wax", '
                  'add a type first.'),
              icon: Icons.spa_rounded,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.l, AppSpace.l, 88),
              children: [
                _card(services.where((s) => !_types.any((t) => t.id == s.serviceTypeId))),
                for (final type in _types) ...[
                  _typeHeader(type),
                  _card(services.where((s) => s.serviceTypeId == type.id), type: type),
                ],
              ],
            )),
      floatingActionButton: !isReady || _category?.isActive != true
          ? null
          : FloatingActionButton.extended(
              onPressed: _addService,
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('Add Service')),
            ),
    );
  }

  Widget _card(Iterable<Service> services, {ServiceType? type}) => services.isEmpty
      ? type == null
          ? const SizedBox.shrink()
          : AppCard(padding: EdgeInsets.zero, children: [
              AppRow(
                leading: Icon(Icons.add_rounded, color: context.colors.textSecondary),
                title: tr('Add a Service Here'),
                onTap: () => _addService(type),
              ),
            ])
      : AppCard(divided: true, children: [
          for (final s in services) ServiceRow(s, key: ValueKey(s.id), showGroup: false),
        ]);

  Widget _typeHeader(ServiceType type) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.m, left: AppSpace.xs),
        child: Row(
          children: [
            Expanded(child: Text(type.name, style: context.text.heading)),
            if (!type.isActive) const InactiveLabel(),
            PopupMenuButton<void>(
              tooltip: tr('Change {type}', {'type': type.name}),
              itemBuilder: (_) => [
                PopupMenuItem(
                    onTap: () => _addService(type), child: Text(tr('Add Service'))),
                PopupMenuItem(onTap: () => _showTypeDialog(type), child: Text(tr('Edit Type'))),
                PopupMenuItem(
                    onTap: () => _changeType((provider) => switchActive(context,
                        name: type.name,
                        isActive: type.isActive,
                        toggle: () => provider.toggleServiceTypeActive(type),
                        undo: () async {
                          await provider.toggleServiceTypeActive(type.copyWith(isActive: false));
                          if (mounted) await _load();
                        })),
                    child: Text(type.isActive ? tr('Deactivate Type') : tr('Activate Type'))),
                PopupMenuItem(
                    onTap: () => _changeType((provider) => confirmDelete(context,
                        failure: tr('The service type could not be deleted. Please try again.'),
                        name: type.name,
                        delete: () => provider.deleteServiceType(type))),
                    child: Text(tr('Delete Type'))),
              ],
            ),
          ],
        ),
      );

  Future<void> _changeType(Future<bool> Function(CategoryProvider provider) change) async {
    if (await change(context.read<CategoryProvider>()) && mounted) await _load();
  }

  Future<void> _showTypeDialog([ServiceType? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final orderCtrl = TextEditingController(
        text: existing != null ? existing.displayOrder.toString() : '');
    final formKey = GlobalKey<FormState>();
    final now = DateTime.now().toIso8601String();
    final provider = context.read<CategoryProvider>();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing != null ? tr('Edit Service Type') : tr('New Service Type')),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: InputDecoration(labelText: tr('Type Name *')),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? tr('Required') : null,
                autofocus: true,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: descCtrl,
                decoration:
                    InputDecoration(labelText: tr('Description (Optional)')),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: orderCtrl,
                decoration:
                    InputDecoration(labelText: tr('Display Order (Optional)')),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr('Cancel'))),
          DialogSaveButton(
            label: existing != null ? tr('Save') : tr('Add'),
            onSave: () async {
              if (!formKey.currentState!.validate()) return false;
              final type = ServiceType(
                id: existing?.id,
                categoryId: widget.categoryId,
                name: nameCtrl.text.trim(),
                description: descCtrl.text.trim().isEmpty
                    ? null
                    : descCtrl.text.trim(),
                createdDate: existing?.createdDate ?? now,
                isActive: existing?.isActive ?? true,
                displayOrder: int.tryParse(orderCtrl.text.trim()) ??
                    existing?.displayOrder ??
                    0,
              );
              if (existing != null) {
                await provider.updateServiceType(type);
              } else {
                await provider.addServiceType(type);
              }
              if (mounted) _load();
              return true;
            },
          ),
        ],
      ),
    );
  }
}
