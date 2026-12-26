import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/service_dialog.dart';
import 'service_row.dart';
import '../../shared/widgets/design.dart';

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
      final services = context.read<ServiceProvider>();
      await context.read<CategoryProvider>().loadCategories();
      await services.loadServices();
      if (mounted && widget.initialCategoryId != null) {
        services.filterByCategory(widget.initialCategoryId);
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
        title: Text(_selectionMode ? '${_selectedIds.length} selected' : 'All Services'),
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
                if (provider.isLoading && provider.allServices.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (provider.loadFailed) return LoadError(onRetry: provider.retry);
                final services = provider.services;
                if (services.isEmpty) {
                  return EmptyState(
                    title: 'No Services',
                    subtitle: 'Add a service, or change the search or category above',
                    icon: Icons.spa_rounded,
                    actionLabel: 'Add Service',
                    onAction: () => showServiceDialog(context),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.m, AppSpace.l, 88),
                  itemCount: services.length,
                  itemBuilder: (context, i) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.s),
                    child: AppCard(padding: EdgeInsets.zero, children: [
                      ServiceRow(
                        services[i],
                        selected: _selectionMode ? _selectedIds.contains(services[i].id) : null,
                        onSelect: _selectionMode ? () => _toggleSelected(services[i].id!) : null,
                      ),
                    ]),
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
              onPressed: () => showServiceDialog(context),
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
      ),
    );
  }
}
