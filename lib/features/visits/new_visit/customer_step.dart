import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/customer_models.dart';
import '../../../core/providers/customer_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/customer_dialogs.dart';
import '../../../shared/widgets/design.dart';

/// Step 1 of a new visit: choose the customer, or add one.
class CustomerStep extends StatefulWidget {
  /// The customers who came last, latest first. They are listed before the rest.
  final List<int> recentIds;
  final ValueChanged<Customer> onSelected;
  const CustomerStep({super.key, this.recentIds = const [], required this.onSelected});

  @override
  State<CustomerStep> createState() => _CustomerStepState();
}

class _CustomerStepState extends State<CustomerStep> {
  final _queryCtrl = TextEditingController();

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _createNewCustomer() async {
    final created = await showNewCustomerDialog(context, typed: _queryCtrl.text);
    if (created != null && mounted) widget.onSelected(created);
  }

  @override
  Widget build(BuildContext context) {
    final query = _queryCtrl.text.trim().toLowerCase();
    final provider = context.watch<CustomerProvider>();
    final customers = provider.allCustomers
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final byId = {for (final c in customers) c.id: c};
    final recent = [for (final id in widget.recentIds) ?byId[id]];
    // Headings and customers, each shown once.
    final items = query.isNotEmpty
        ? <Object>[
            for (final c in customers)
              if (c.name.toLowerCase().contains(query) || (c.phone?.contains(query) ?? false)) c,
          ]
        : <Object>[
            if (recent.isNotEmpty) ...[tr('Recent'), ...recent],
            if (recent.length < customers.length) ...[
              recent.isEmpty ? tr('All customers') : tr('Other customers'),
              for (final c in customers)
                if (!widget.recentIds.contains(c.id)) c,
            ],
          ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.l, AppSpace.l, AppSpace.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _queryCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: tr('Search by name or phone'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _queryCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded),
                          tooltip: tr('Clear search'),
                          onPressed: () => setState(_queryCtrl.clear),
                        ),
                ),
              ),
              const SizedBox(height: AppSpace.m),
              OutlinedButton.icon(
                onPressed: _createNewCustomer,
                icon: const Icon(Icons.person_add_rounded, size: 20),
                label: Text(tr('New Customer')),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    query.isEmpty ? tr('No customers yet') : tr('No customers found'),
                    style: context.text.body,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.xl),
                  itemCount: items.length,
                  itemBuilder: (context, i) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.s),
                    child: switch (items[i]) {
                      final Customer c => AppCard(
                        divided: true,
                        children: [
                          AppRow(
                            leading: InitialsAvatar(c.name),
                            title: c.name,
                            subtitle: provider.detailsOf(c),
                            onTap: () => widget.onSelected(c),
                          ),
                        ],
                      ),
                      final heading => Padding(
                        padding: const EdgeInsets.only(top: AppSpace.s),
                        child: Text('$heading', style: context.text.heading),
                      ),
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
