import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/expense_provider.dart';
import '../../core/models/visit_models.dart';
import '../../shared/widgets/load_and_save.dart';

class ExpenseCategoriesScreen extends StatelessWidget {
  const ExpenseCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F0F5),
      appBar: AppBar(title: const Text('Expense Categories')),
      body: Consumer<ExpenseProvider>(
        builder: (context, provider, _) {
          if (provider.loadFailed) return LoadError(onRetry: provider.retry);
          final cats = provider.categories;
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (ctx, i) => Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE0E0E0)),
              ),
              child: ListTile(
                leading: const Icon(Icons.label_rounded, color: AppColors.warning),
                title: Text(cats[i].name, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') {
                      _showDialog(context, cats[i]);
                    } else if (v == 'toggle') {
                      trySave(context, () => provider.updateCategory(ExpenseCategory(
                          id: cats[i].id, name: cats[i].name, isActive: !cats[i].isActive)));
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'toggle', child: Text(cats[i].isActive ? 'Deactivate' : 'Activate')),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Category'),
      ),
    );
  }

  Future<void> _showDialog(BuildContext context, [ExpenseCategory? existing]) async {
    final provider = context.read<ExpenseProvider>();
    var name = existing?.name ?? '';
    final formKey = GlobalKey<FormState>();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'New Category' : 'Edit Category'),
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: name,
            decoration: const InputDecoration(labelText: 'Category Name'),
            autofocus: true,
            validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
            onChanged: (v) => name = v,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          DialogSaveButton(
            label: existing == null ? 'Add' : 'Save',
            onSave: () async {
              if (!formKey.currentState!.validate()) return false;
              final category = ExpenseCategory(
                  id: existing?.id, name: name.trim(), isActive: existing?.isActive ?? true);
              if (existing == null) {
                await provider.addCategory(category);
              } else {
                await provider.updateCategory(category);
              }
              return true;
            },
          ),
        ],
      ),
    );
  }
}
