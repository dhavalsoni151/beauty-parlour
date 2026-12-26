import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/models/customer_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/load_and_save.dart';

class ServicesScreen extends StatefulWidget {
  final int? initialCategoryId;
  const ServicesScreen({super.key, this.initialCategoryId});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  bool _selectionMode = false;
  final Set<int> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<CategoryProvider>().loadCategories();
      await context.read<ServiceProvider>().loadServices();
      if (widget.initialCategoryId != null) {
        context.read<ServiceProvider>().filterByCategory(widget.initialCategoryId);
      }
    });
  }

  void _toggleSelectionMode() {
    setState(() {
      _selectionMode = !_selectionMode;
      if (!_selectionMode) _selectedIds.clear();
    });
  }

  void _toggleSelected(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_selectionMode ? '${_selectedIds.length} selected' : 'Services'),
        actions: [
          if (_selectionMode)
            IconButton(
              tooltip: 'Share selected on WhatsApp',
              icon: const Icon(Icons.share_rounded),
              onPressed: _selectedIds.isEmpty ? null : _shareSelected,
            ),
          IconButton(
            tooltip: _selectionMode ? 'Cancel selection' : 'Select services to share',
            icon: Icon(_selectionMode ? Icons.close_rounded : Icons.checklist_rounded),
            onPressed: _toggleSelectionMode,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AppSearchBar(
              hint: 'Search services...',
              onChanged: (q) => context.read<ServiceProvider>().search(q),
            ),
          ),
          Consumer<CategoryProvider>(
            builder: (context, catProvider, _) {
              return Consumer<ServiceProvider>(
                builder: (context, svcProvider, _) {
                  final cats = catProvider.activeCategories;
                  if (cats.isEmpty) return const SizedBox.shrink();
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Row(
                      children: [
                        _buildChip('All', null, svcProvider),
                        ...cats.map((c) => _buildChip(c.name, c.id!, svcProvider)),
                      ],
                    ),
                  );
                },
              );
            },
          ),
          Expanded(
            child: Consumer<ServiceProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (provider.loadFailed) return LoadError(onRetry: provider.retry);
                final services = provider.services;
                if (services.isEmpty) {
                  return EmptyState(
                    title: 'No Services',
                    subtitle: 'Add services to start billing customers',
                    icon: Icons.spa_rounded,
                    actionLabel: 'Add Service',
                    onAction: () => _showServiceDialog(context),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                  itemCount: services.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _ServiceCard(
                    service: services[i],
                    selectionMode: _selectionMode,
                    selected: _selectedIds.contains(services[i].id),
                    onSelectToggle: () => _toggleSelected(services[i].id!),
                    onEdit: () => _showServiceDialog(context, services[i]),
                    onToggle: () =>
                        trySave(context, () => provider.toggleActive(services[i])),
                    onToggleFavorite: () =>
                        trySave(context, () => provider.toggleFavorite(services[i])),
                    onDelete: () => _deleteService(context, services[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: _selectionMode
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showServiceDialog(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Service'),
            ),
    );
  }

  Future<void> _shareSelected() async {
    final all = context.read<ServiceProvider>().allServices;
    final selected = all.where((s) => _selectedIds.contains(s.id)).toList();
    if (selected.isEmpty) return;
    final String parlourName = context.read<SettingsProvider>().parlourName;
    final buffer = StringBuffer();
    if (parlourName.isNotEmpty) {
      buffer.writeln('*$parlourName*');
    }
    buffer.writeln('*Services*');
    buffer.writeln();
    for (final s in selected) {
      final typeLabel = (s.serviceTypeName != null && s.serviceTypeName!.isNotEmpty)
          ? ' (${s.serviceTypeName})'
          : '';
      final catLabel = (s.categoryName != null && s.categoryName!.isNotEmpty)
          ? '[${s.categoryName}] '
          : '';
      buffer.writeln('• $catLabel${s.name}$typeLabel — ${AppFormatters.formatCurrency(s.defaultPrice)}');
    }
    final sent = await WhatsAppShare.previewAndSend(
      context,
      title: 'Share Selected Services',
      message: buffer.toString().trim(),
      subject: 'Services',
    );
    if (sent && mounted) _toggleSelectionMode();
  }

  Widget _buildChip(String label, int? categoryId, ServiceProvider provider) {
    final selected = provider.selectedCategoryId == categoryId;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => provider.filterByCategory(categoryId),
        backgroundColor: Colors.white,
        selectedColor: AppColors.primary,
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppColors.textSecondary,
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
        ),
        checkmarkColor: Colors.white,
        side: BorderSide(color: selected ? AppColors.primary : AppColors.divider),
      ),
    );
  }

  static const _typesNotLoaded =
      'The service types could not be loaded. Please try again.';

  Future<void> _showServiceDialog(BuildContext context, [Service? existing]) async {
    final catProvider = context.read<CategoryProvider>();
    final cats = catProvider.activeCategories;
    if (cats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add a category first')),
      );
      return;
    }

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl =
        TextEditingController(text: existing?.defaultPrice.toStringAsFixed(0) ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final orderCtrl = TextEditingController(
        text: existing != null ? existing.displayOrder.toString() : '');
    int? selectedCategoryId = existing?.categoryId ?? cats.first.id;
    int? selectedTypeId = existing?.serviceTypeId;
    var types = <ServiceType>[];
    if (selectedCategoryId != null) {
      final loaded = await trySave(
          context,
          () async => types =
              await catProvider.getServiceTypesForCategory(selectedCategoryId!),
          failure: _typesNotLoaded);
      if (!loaded) return;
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
                () async => loaded =
                    await catProvider.getServiceTypesForCategory(categoryId),
                failure: _typesNotLoaded);
            // The dialog may be closed, or another category chosen since.
            if (!ctx.mounted || selectedCategoryId != categoryId) return;
            setDialogState(() {
              types = loaded;
              if (selectedTypeId != null &&
                  !types.any((t) => t.id == selectedTypeId)) {
                selectedTypeId = null;
              }
            });
          }

          return AlertDialog(
            title: Text(existing != null ? 'Edit Service' : 'New Service'),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<int>(
                      value: selectedCategoryId,
                      decoration: const InputDecoration(labelText: 'Category *'),
                      items: cats
                          .map((c) => DropdownMenuItem<int>(
                              value: c.id!, child: Text(c.name)))
                          .toList(),
                      onChanged: (v) {
                        setDialogState(() {
                          selectedCategoryId = v;
                          selectedTypeId = null;
                          types = [];
                        });
                        if (v != null) reloadTypes(v);
                      },
                      validator: (v) => v == null ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int?>(
                      value: selectedTypeId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                          labelText: 'Service Type (Optional)'),
                      items: [
                        const DropdownMenuItem<int?>(
                            value: null, child: Text('None (directly under category)')),
                        ...types.map((t) => DropdownMenuItem<int?>(
                            value: t.id, child: Text(t.name))),
                      ],
                      onChanged: (v) =>
                          setDialogState(() => selectedTypeId = v),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Service Name *'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                      autofocus: true,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: priceCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Default Price (₹) *', prefixText: '₹ '),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Required';
                        final parsed = double.tryParse(v);
                        if (parsed == null) return 'Invalid';
                        if (parsed < 0) return 'Must be >= 0';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Description (Optional)'),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: orderCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Display Order (Optional)'),
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              DialogSaveButton(
                label: existing != null ? 'Save' : 'Add',
                onSave: () async {
                  if (!formKey.currentState!.validate()) return false;
                  final svc = Service(
                    id: existing?.id,
                    categoryId: selectedCategoryId!,
                    serviceTypeId: selectedTypeId,
                    name: nameCtrl.text.trim(),
                    defaultPrice: double.parse(priceCtrl.text),
                    description: descCtrl.text.trim().isEmpty
                        ? null
                        : descCtrl.text.trim(),
                    createdDate: existing?.createdDate ?? now,
                    isActive: existing?.isActive ?? true,
                    displayOrder: int.tryParse(orderCtrl.text.trim()) ??
                        existing?.displayOrder ??
                        0,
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

  Future<void> _deleteService(BuildContext context, Service service) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Service?'),
        content: Text(
            'Are you sure you want to delete "${service.name}"? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;
    final provider = context.read<ServiceProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await trySave(context, () => provider.deleteService(service),
        failure: 'The service could not be deleted. Please try again.');
    if (deleted) {
      messenger.showSnackBar(SnackBar(content: Text('"${service.name}" deleted')));
    }
  }
}

class _ServiceCard extends StatelessWidget {
  final Service service;
  final bool selectionMode;
  final bool selected;
  final VoidCallback onSelectToggle;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onToggleFavorite;
  final VoidCallback onDelete;

  const _ServiceCard(
      {required this.service,
      required this.selectionMode,
      required this.selected,
      required this.onSelectToggle,
      required this.onEdit,
      required this.onToggle,
      required this.onToggleFavorite,
      required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: selectionMode ? onSelectToggle : null,
      child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: selected
            ? AppColors.primaryContainer
            : (service.isActive ? Colors.white : const Color(0xFFF5F5F5)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: selected ? AppColors.primary : AppColors.divider),
      ),
      child: Row(
        children: [
          if (selectionMode) ...[
            Checkbox(value: selected, onChanged: (_) => onSelectToggle()),
            const SizedBox(width: 4),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(service.categoryName ?? '',
                style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service.name,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: service.isActive
                          ? AppColors.textPrimary
                          : AppColors.textHint,
                    )),
                if (service.serviceTypeName != null &&
                    service.serviceTypeName!.isNotEmpty)
                  Text(service.serviceTypeName!,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                if (!service.isActive)
                  const Text('Inactive',
                      style:
                          TextStyle(fontSize: 11, color: AppColors.textHint)),
              ],
            ),
          ),
          Text(AppFormatters.formatCurrency(service.defaultPrice),
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary)),
          IconButton(
            icon: Icon(
              service.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: service.isFavorite ? AppColors.warning : AppColors.textHint,
              size: 22,
            ),
            tooltip: service.isFavorite ? 'Remove from favorites' : 'Mark as favorite',
            onPressed: onToggleFavorite,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded,
                color: AppColors.textHint, size: 20),
            onSelected: (v) {
              if (v == 'edit') {
                onEdit();
              } else if (v == 'toggle') {
                onToggle();
              } else if (v == 'favorite') {
                onToggleFavorite();
              } else if (v == 'delete') {
                onDelete();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                      leading: Icon(Icons.edit_rounded),
                      title: Text('Edit'),
                      dense: true)),
              PopupMenuItem(
                  value: 'favorite',
                  child: ListTile(
                    leading: Icon(service.isFavorite
                        ? Icons.star_border_rounded
                        : Icons.star_rounded),
                    title: Text(service.isFavorite
                        ? 'Remove from Favorites'
                        : 'Mark as Favorite'),
                    dense: true,
                  )),
              PopupMenuItem(
                  value: 'toggle',
                  child: ListTile(
                    leading: Icon(service.isActive
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded),
                    title: Text(service.isActive ? 'Deactivate' : 'Activate'),
                    dense: true,
                  )),
              const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                      leading: Icon(Icons.delete_rounded, color: AppColors.error),
                      title: Text('Delete', style: TextStyle(color: AppColors.error)),
                      dense: true)),
            ],
          ),
        ],
      ),
      ),
    );
  }
}
