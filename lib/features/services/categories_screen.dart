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
        title: const Text('Service Categories'),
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
          if (provider.isLoading) return const Center(child: CircularProgressIndicator());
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
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _CategoryCard(
              category: cats[i],
              onEdit: () => _showCategoryDialog(context, provider, cats[i]),
              onToggle: () => trySave(context, () => provider.toggleActive(cats[i])),
              onDelete: () => _deleteCategory(context, provider, cats[i]),
              onViewTypes: () =>
                  context.push('/service-types?categoryId=${cats[i].id}'),
              onViewServices: () =>
                  context.push('/services?categoryId=${cats[i].id}'),
              onShare: () => _shareCategory(context, cats[i]),
            ),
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
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${category.name}" has no active services to share')));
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

  Future<void> _deleteCategory(
      BuildContext context, CategoryProvider provider, Category category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Category?'),
        content: Text(
            'Are you sure you want to delete "${category.name}"? This cannot be undone.'),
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
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await trySave(context, () => provider.deleteCategory(category),
        failure: 'The category could not be deleted. Please try again.');
    if (deleted) {
      messenger.showSnackBar(SnackBar(content: Text('"${category.name}" deleted')));
    }
  }
}

class _CategoryCard extends StatelessWidget {
  final Category category;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback onViewTypes;
  final VoidCallback onViewServices;
  final VoidCallback onShare;

  const _CategoryCard({
    required this.category,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
    required this.onViewTypes,
    required this.onViewServices,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onViewTypes,
      child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: category.isActive ? Colors.white : const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: category.isActive ? AppColors.primaryContainer : AppColors.divider,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.spa_rounded,
              color: category.isActive ? AppColors.primary : AppColors.textHint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(category.name,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: category.isActive ? AppColors.textPrimary : AppColors.textHint,
                  )),
                Text(
                  '${category.serviceTypeCount} Types • ${category.serviceCount} Services',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: AppColors.textHint),
            onSelected: (v) {
              if (v == 'edit') {
                onEdit();
              } else if (v == 'toggle') {
                onToggle();
              } else if (v == 'types') {
                onViewTypes();
              } else if (v == 'services') {
                onViewServices();
              } else if (v == 'share') {
                onShare();
              } else if (v == 'delete') {
                onDelete();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'types', child: ListTile(
                leading: Icon(Icons.account_tree_rounded), title: Text('View Service Types'), dense: true)),
              const PopupMenuItem(value: 'services', child: ListTile(
                leading: Icon(Icons.list_rounded), title: Text('View Services'), dense: true)),
              const PopupMenuItem(value: 'share', child: ListTile(
                leading: Icon(Icons.share_rounded), title: Text('Share on WhatsApp'), dense: true)),
              const PopupMenuItem(value: 'edit', child: ListTile(
                leading: Icon(Icons.edit_rounded), title: Text('Edit'), dense: true)),
              PopupMenuItem(value: 'toggle', child: ListTile(
                leading: Icon(category.isActive ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                title: Text(category.isActive ? 'Deactivate' : 'Activate'),
                dense: true,
              )),
              const PopupMenuItem(value: 'delete', child: ListTile(
                leading: Icon(Icons.delete_rounded, color: AppColors.error),
                title: Text('Delete', style: TextStyle(color: AppColors.error)),
                dense: true,
              )),
            ],
          ),
        ],
      ),
      ),
    );
  }
}
