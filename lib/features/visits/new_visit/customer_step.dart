import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/customer_models.dart';
import '../../../core/providers/customer_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/customer_dialogs.dart';
import 'step_header.dart';

/// Step 1 of a new visit: choose the customer, or add one.
class CustomerStep extends StatefulWidget {
  final ValueChanged<Customer> onSelected;
  const CustomerStep({super.key, required this.onSelected});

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
    final created = await showNewCustomerDialog(context);
    if (created != null && mounted) widget.onSelected(created);
  }

  @override
  Widget build(BuildContext context) {
    final query = _queryCtrl.text;
    final customers =
        context
            .watch<CustomerProvider>()
            .allCustomers
            .where(
              (c) =>
                  c.name.toLowerCase().contains(query.toLowerCase()) ||
                  (c.phone?.contains(query) ?? false),
            )
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StepHeader('Select Customer', Icons.person_rounded, step: 0),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: TextField(
            controller: _queryCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search by name or phone...',
              prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textHint),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_queryCtrl.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear_rounded, color: AppColors.textHint, size: 18),
                      onPressed: () => setState(_queryCtrl.clear),
                    ),
                ],
              ),
            ),
          ),
        ),
        // New customer button
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: OutlinedButton.icon(
            onPressed: _createNewCustomer,
            icon: const Icon(Icons.person_add_rounded, size: 18),
            label: const Text('New Customer'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 48)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            _queryCtrl.text.isEmpty
                ? '${customers.length} customers · tap to select'
                : '${customers.length} results',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textHint,
            ),
          ),
        ),
        Expanded(
          child: customers.isEmpty
              ? const Center(
                  child: Text('No customers found', style: TextStyle(color: AppColors.textHint)),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                  itemCount: customers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final c = customers[i];
                    final initials = c.name
                        .trim()
                        .split(' ')
                        .map((w) => w.isNotEmpty ? w[0] : '')
                        .take(2)
                        .join()
                        .toUpperCase();
                    final avatarColor =
                        AppColors.chartColors[c.name.hashCode.abs() % AppColors.chartColors.length];
                    return Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => widget.onSelected(c),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.divider),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: avatarColor.withValues(alpha: 0.15),
                                child: Text(
                                  initials,
                                  style: TextStyle(
                                    color: avatarColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.name,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    if (c.phone != null && c.phone!.isNotEmpty)
                                      Text(
                                        c.phone!,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.primary,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
