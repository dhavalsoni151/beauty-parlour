import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/l10n.dart';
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
        ..setGroup(null)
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
                  ? EmptyState(
                      title: tr('Choose a Customer'),
                      subtitle: tr('Their visits and balance appear here'),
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
      backgroundColor: context.colors.background,
      appBar: AppBar(
        title: Text(tr('Customers')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: AppSearchBar(
              hint: tr('Search by name or phone'),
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
                  for (final (label, inactive) in [(tr('Active'), false), (tr('Inactive'), true)])
                    ChoiceChip(
                      label: Text(label),
                      selected: provider.showInactive == inactive,
                      onSelected: (_) => provider.setShowInactive(inactive),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.groups_rounded, size: 18),
                    label: Text(tr('Groups')),
                    onPressed: () =>
                        context.push('/customer-groups').then((_) => _loadCustomers()),
                  ),
                ],
                ),
              ),
            ),
          ),
          Consumer<CustomerProvider>(
            builder: (context, provider, _) => provider.groups.isEmpty
                ? const SizedBox.shrink()
                : Container(
                    alignment: Alignment.centerLeft,
                    child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.xs),
                    child: Row(
                      spacing: AppSpace.s,
                      children: [
                        ChoiceChip(
                          label: Text(tr('Everyone')),
                          selected: provider.groupId == null,
                          onSelected: (_) => provider.setGroup(null),
                        ),
                        for (final group in provider.groups)
                          ChoiceChip(
                            label: Text(group.name),
                            selected: provider.groupId == group.id,
                            onSelected: (_) => provider.setGroup(group.id),
                          ),
                      ],
                    ),
                  )),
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
                if (customers.isEmpty && provider.groupId != null) {
                  return EmptyState(
                    title: tr('No One Here'),
                    subtitle: tr('No customer in this group matches. Tap Groups to add some.'),
                    icon: Icons.groups_rounded,
                  );
                }
                if (customers.isEmpty && provider.showInactive) {
                  return EmptyState(
                    title: tr('No Inactive Customers'),
                    subtitle: tr('Customers you deactivate appear here'),
                    icon: Icons.people_rounded,
                  );
                }
                if (customers.isEmpty && provider.allCustomers.isNotEmpty) {
                  return EmptyState(
                    title: tr('No Matches'),
                    subtitle: tr('Try another name or phone number'),
                    icon: Icons.search_off_rounded,
                  );
                }
                if (customers.isEmpty) {
                  return EmptyState(
                    title: tr('No Customers Yet'),
                    subtitle: tr('Add one to make a bill or book an appointment.'),
                    icon: Icons.people_rounded,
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
        label: Text(tr('Add Customer')),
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
                ? tr('No visits yet')
                : tr('Last visit {lastVisit}',
                    {'lastVisit': AppFormatters.formatDate(summary.lastVisit)}),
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
                            style: context.text.row.copyWith(color: context.colors.error)),
                        Text(tr('to pay'), style: context.text.label),
                      ],
                    ),
                  ),
                ),
              if (customer.isActive)
                IconButton(
                  icon: Icon(Icons.add_circle_outline_rounded, color: context.brandColor),
                  onPressed: () =>
                      context.push('/new-visit?customerId=${customer.id}').then((_) => onReturn()),
                  tooltip: tr('New Visit'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
