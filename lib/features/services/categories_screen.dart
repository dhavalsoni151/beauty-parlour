import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/models/customer_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/load_and_save.dart';
import 'price_list.dart';
import 'service_row.dart';
import '../../shared/widgets/design.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CategoryProvider>().loadCategories();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Services'),
        actions: [
          IconButton(
            icon: const Icon(Icons.playlist_add_rounded),
            tooltip: 'Add common services',
            onPressed: () => context.push('/starter-services'),
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_rounded),
            tooltip: 'Share price list',
            onPressed: () =>
                showSharePriceList(context, context.read<CategoryProvider>().categories),
          ),
        ],
      ),
      body: Consumer<CategoryProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.categories.isEmpty) return const LoadingRows();
          if (provider.loadFailed) return LoadError(onRetry: provider.retry);
          final cats = provider.categories;
          if (cats.isEmpty) {
            return EmptyState(
              title: 'No Categories',
              subtitle: 'Add categories to organize your services',
              icon: Icons.category_rounded,
              actionLabel: 'Add Category',
              onAction: () => _showCategoryDialog(context, provider),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.l, AppSpace.l, 88),
            children: [
              AppCard(padding: EdgeInsets.zero, children: [
                AppRow(
                  leading: const Icon(Icons.search_rounded, color: AppColors.textSecondary),
                  title: 'All Services',
                  subtitle: 'Search, edit or share them',
                  onTap: () => _open('/services'),
                ),
              ]),
              const SizedBox(height: AppSpace.xl),
              const SectionHeader(title: 'Categories'),
              const SizedBox(height: AppSpace.s),
              AppCard(divided: true, children: [for (final c in cats) _row(c, provider)]),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCategoryDialog(context, context.read<CategoryProvider>()),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Category'),
      ),
    );
  }

  /// Opens another screen; the counts may have changed when it closes.
  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await context.read<CategoryProvider>().loadCategories();
  }

  Widget _row(Category c, CategoryProvider provider) => InkWell(
        onTap: () => _open('/service-types?categoryId=${c.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.xs, AppSpace.s),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name, style: AppText.row),
                    Text(
                      [
                        '${c.serviceCount} ${c.serviceCount == 1 ? 'service' : 'services'}',
                        if (c.serviceTypeCount > 0)
                          '${c.serviceTypeCount} ${c.serviceTypeCount == 1 ? 'type' : 'types'}',
                      ].join(', '),
                      style: AppText.label,
                    ),
                    if (!c.isActive) inactiveLabel,
                  ],
                ),
              ),
              PopupMenuButton<void>(
              tooltip: 'More for ${c.name}',
                itemBuilder: (_) => [
                  PopupMenuItem(
                      onTap: () => _showCategoryDialog(context, provider, c),
                      child: const Text('Edit')),
                  PopupMenuItem(
                      onTap: () => _shareCategory(context, c),
                      child: const Text('Share on WhatsApp')),
                  PopupMenuItem(
                      onTap: () => switchActive(context,
                          name: c.name,
                          isActive: c.isActive,
                          toggle: () => provider.toggleActive(c),
                          undo: () => provider.toggleActive(c.copyWith(isActive: false))),
                      child: Text(c.isActive ? 'Deactivate' : 'Activate')),
                  PopupMenuItem(
                      onTap: () => confirmDelete(context,
                          what: 'category', name: c.name, delete: () => provider.deleteCategory(c)),
                      child: const Text('Delete')),
                ],
              ),
            ],
          ),
        ),
      );

  Future<void> _showCategoryDialog(BuildContext context, CategoryProvider provider, [Category? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final orderCtrl = TextEditingController(
        text: existing != null ? existing.displayOrder.toString() : '');
    final formKey = GlobalKey<FormState>();
    final now = DateTime.now().toIso8601String();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing != null ? 'Edit Category' : 'New Category'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Category Name *'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                autofocus: true,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: 'Description (Optional)'),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: orderCtrl,
                decoration:
                    const InputDecoration(labelText: 'Display Order (Optional)'),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          DialogSaveButton(
            label: existing != null ? 'Save' : 'Add',
            onSave: () async {
              if (!formKey.currentState!.validate()) return false;
              final cat = Category(
                id: existing?.id,
                name: nameCtrl.text.trim(),
                description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                createdDate: existing?.createdDate ?? now,
                isActive: existing?.isActive ?? true,
                displayOrder: int.tryParse(orderCtrl.text.trim()) ??
                    existing?.displayOrder ??
                    0,
              );
              if (existing != null) {
                await provider.updateCategory(cat);
              } else {
                await provider.addCategory(cat);
              }
              return true;
            },
          ),
        ],
      ),
    );
  }

  /// Builds a WhatsApp-ready list of all active services in [category] and
  /// shows the preview/send dialog.
  Future<void> _shareCategory(BuildContext context, Category category) async {
    final provider = context.read<ServiceProvider>();
    var services = <Service>[];
    final loaded = await trySave(context,
        () async => services = await provider.getServicesForCategory(category.id!),
        failure: 'The services could not be loaded. Please try again.');
    if (!loaded || !context.mounted) return;
    if (services.isEmpty) {
      showMessage(context, '"${category.name}" has no active services to share');
      return;
    }
    final String parlourName = context.read<SettingsProvider>().parlourName;
    final buffer = StringBuffer();
    if (parlourName.isNotEmpty) {
      buffer.writeln('*$parlourName*');
    }
    buffer.writeln('*${category.name} — Services*');
    buffer.writeln();
    for (final s in services) {
      final typeLabel = (s.serviceTypeName != null && s.serviceTypeName!.isNotEmpty)
          ? ' (${s.serviceTypeName})'
          : '';
      buffer.writeln('• ${s.name}$typeLabel — ${AppFormatters.formatCurrency(s.defaultPrice)}');
    }
    if (!context.mounted) return;
    await WhatsAppShare.previewAndSend(
      context,
      title: 'Share ${category.name} Services',
      message: buffer.toString().trim(),
      subject: '${category.name} Services',
    );
  }
}
