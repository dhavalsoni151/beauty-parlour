import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/expense_provider.dart';
import '../../core/models/visit_models.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';

class ExpenseCategoriesScreen extends StatelessWidget {
  const ExpenseCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(title: const Text('Expense Categories')),
      body: Consumer<ExpenseProvider>(
        builder: (context, provider, _) {
          if (provider.loadFailed) return LoadError(onRetry: provider.retry);
          final cats = provider.categories;
          if (cats.isEmpty) {
            return const EmptyState(
              title: 'No Categories',
              subtitle: 'Add one, such as Rent, to sort your expenses.',
              icon: Icons.label_rounded,
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              AppCard(divided: true, children: [
                for (final c in cats)
                  InkWell(
                    onTap: () => _showDialog(context, c),
                    child: AppRow(
                      title: c.name,
                      trailing: PopupMenuButton<VoidCallback>(
                        tooltip: 'More for ${c.name}',
                        onSelected: (action) => action(),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                              value: () => _showDialog(context, c), child: const Text('Edit')),
                          PopupMenuItem(
                            value: () => trySave(
                                context,
                                () => provider.updateCategory(ExpenseCategory(
                                    id: c.id, name: c.name, isActive: !c.isActive))),
                            child: Text(c.isActive ? 'Deactivate' : 'Activate'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ]),
            ],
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
