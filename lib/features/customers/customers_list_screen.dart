import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/models/customer_models.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';

class CustomersListScreen extends StatefulWidget {
  const CustomersListScreen({super.key});

  @override
  State<CustomersListScreen> createState() => _CustomersListScreenState();
}

class _CustomersListScreenState extends State<CustomersListScreen> {
  Future<void> _loadCustomers() => context.read<CustomerProvider>().loadCustomers();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // The provider outlives this screen, so clear the last visit's filters.
      context.read<CustomerProvider>()
        ..setShowInactive(false)
        ..search('');
      _loadCustomers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Customers'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: AppSearchBar(
              hint: 'Search by name or phone...',
              onChanged: (q) => context.read<CustomerProvider>().search(q),
            ),
          ),
          Consumer<CustomerProvider>(
            builder: (context, provider, _) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Row(
                children: [
                  for (final (label, inactive) in const [('Active', false), ('Inactive', true)]) ...[
                    ChoiceChip(
                      label: Text(label),
                      selected: provider.showInactive == inactive,
                      onSelected: (_) => provider.setShowInactive(inactive),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: Consumer<CustomerProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (provider.loadFailed) return LoadError(onRetry: provider.retry);
                final customers = provider.customers;
                if (customers.isEmpty && provider.showInactive) {
                  return const EmptyState(
                    title: 'No Inactive Customers',
                    subtitle: 'Customers you deactivate appear here',
                    icon: Icons.people_outline,
                  );
                }
                if (customers.isEmpty && provider.allCustomers.isNotEmpty) {
                  return const EmptyState(
                    title: 'No Matches',
                    subtitle: 'Try another name or phone number',
                    icon: Icons.search_off_rounded,
                  );
                }
                if (customers.isEmpty) {
                  return EmptyState(
                    title: 'No Customers Yet',
                    subtitle: 'Add your first customer to get started',
                    icon: Icons.people_rounded,
                    actionLabel: 'Add Customer',
                    onAction: () =>
                        context.push('/customer/new').then((_) => _loadCustomers()),
                  );
                }
                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: _loadCustomers,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                    itemCount: customers.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) => _CustomerCard(customer: customers[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            context.push('/customer/new').then((_) => _loadCustomers()),
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('Add Customer'),
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  final Customer customer;
  const _CustomerCard({required this.customer});

  @override
  Widget build(BuildContext context) {
    final initials = customer.name.trim().isNotEmpty
        ? customer.name.trim().split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(2).join().toUpperCase()
        : '?';

    return GestureDetector(
      onTap: () => context.push('/customer/${customer.id}/profile'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primaryLight, AppColors.primary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(initials,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(customer.name,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary))),
                      if (!customer.isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.divider,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text('Inactive',
                            style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                        ),
                    ],
                  ),
                  if (customer.phone != null && customer.phone!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(customer.phone!,
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  ],
                  if (customer.notes != null && customer.notes!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(customer.notes!,
                      style: const TextStyle(fontSize: 12, color: AppColors.textHint),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.add_circle_rounded, color: AppColors.primary),
                  onPressed: () => context.push('/new-visit?customerId=${customer.id}'),
                  tooltip: 'New Visit',
                  visualDensity: VisualDensity.compact,
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
