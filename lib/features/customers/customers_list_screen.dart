import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/models/customer_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';
import 'customer_profile_screen.dart';

class CustomersListScreen extends StatefulWidget {
  const CustomersListScreen({super.key});

  @override
  State<CustomersListScreen> createState() => _CustomersListScreenState();
}

class _CustomersListScreenState extends State<CustomersListScreen> {
  /// The customer shown beside the list on a wide screen.
  int? _shownId;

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
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 900) return PageWidth(_list());
        return Row(
          children: [
            SizedBox(width: 380, child: _list(beside: true)),
            const VerticalDivider(),
            Expanded(
              child: _shownId == null
                  ? const EmptyState(
                      title: 'Choose a Customer',
                      subtitle: 'Their visits and balance appear here',
                      icon: Icons.people_rounded,
                    )
                  : PageWidth(CustomerProfileScreen(
                      key: ValueKey(_shownId),
                      customerId: _shownId!,
                      onChanged: _loadCustomers,
                    )),
            ),
          ],
        );
      });

  Widget _list({bool beside = false}) {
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
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                spacing: AppSpace.s,
                children: [
                  for (final (label, inactive) in const [('Active', false), ('Inactive', true)])
                    ChoiceChip(
                      label: Text(label),
                      selected: provider.showInactive == inactive,
                      onSelected: (_) => provider.setShowInactive(inactive),
                    ),
                ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Consumer<CustomerProvider>(
              builder: (context, provider, _) {
                // While refreshing, the list stays.
                if (provider.isLoading && provider.customers.isEmpty) {
                  return const LoadingRows();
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
                  color: context.brandColor,
                  onRefresh: _loadCustomers,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.xs, AppSpace.l, 88),
                    itemCount: customers.length,
                    itemBuilder: (context, i) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.s),
                      child: _CustomerCard(
                        customer: customers[i],
                        summary: provider.summaryOf(customers[i].id!),
                        onReturn: _loadCustomers,
                        isShown: beside && _shownId == customers[i].id,
                        onTap: beside ? () => setState(() => _shownId = customers[i].id) : null,
                      ),
                    ),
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
  final ({DateTime lastVisit, double pending})? summary;

  /// Runs when a screen opened from here closes, as it may have changed them.
  final VoidCallback onReturn;

  /// Shows the customer beside the list, where there is room.
  final VoidCallback? onTap;
  final bool isShown;
  const _CustomerCard({
    required this.customer,
    required this.summary,
    required this.onReturn,
    this.onTap,
    this.isShown = false,
  });

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    return AppCard(
      padding: EdgeInsets.zero,
      isSelected: isShown,
      onTap: onTap ??
          () => context.push('/customer/${customer.id}/profile').then((_) => onReturn()),
      children: [
        AppRow(
          leading: InitialsAvatar(customer.name),
          title: customer.name,
          subtitle: [
            if ((customer.phone ?? '').isNotEmpty) customer.phone!,
            summary == null
                ? 'No visits yet'
                : 'Last visit ${AppFormatters.formatDate(summary.lastVisit)}',
          ].join('\n'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (summary != null && summary.pending > 0)
                // Large text shrinks here instead of pushing the name away.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 96),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(AppFormatters.formatCurrency(summary.pending),
                            style: AppText.row.copyWith(color: AppColors.error)),
                        const Text('to pay', style: AppText.label),
                      ],
                    ),
                  ),
                ),
              if (customer.isActive)
                IconButton(
                  icon: Icon(Icons.add_circle_outline_rounded, color: context.brandColor),
                  onPressed: () =>
                      context.push('/new-visit?customerId=${customer.id}').then((_) => onReturn()),
                  tooltip: 'New Visit',
                ),
            ],
          ),
        ),
      ],
    );
  }
}
