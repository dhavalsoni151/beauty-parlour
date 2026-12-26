import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/app_feature.dart';
import '../../../core/models/customer_models.dart';
import '../../../core/models/package_models.dart';
import '../../../core/providers/category_provider.dart';
import '../../../core/providers/package_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/load_and_save.dart';
import '../../../shared/widgets/service_dialog.dart';
import '../../../shared/widgets/service_picker.dart';
import '../../packages/package_picker_sheet.dart';
import '../bill_draft.dart';
import 'bill_summary.dart';
import 'step_header.dart';

/// Step 2 of a new visit: choose services or a package, and any discount.
class ServicesStep extends StatelessWidget {
  final BillDraft bill;
  final Customer customer;
  final DateTime visitDate;

  /// Called after [bill] was changed.
  final VoidCallback onChanged;
  final VoidCallback onChangeCustomer;
  final VoidCallback onProceed;

  /// Null when there is no earlier visit to repeat.
  final VoidCallback? onRepeatLastVisit;

  const ServicesStep({
    super.key,
    required this.bill,
    required this.customer,
    required this.visitDate,
    required this.onChanged,
    required this.onChangeCustomer,
    required this.onProceed,
    this.onRepeatLastVisit,
  });

  /// Opens the package picker for the current visit date, re-validates the
  /// chosen package (business rule: validate again on every use), then
  /// replaces any previously-selected package with the newly chosen one and
  /// auto-adds its services to the bill.
  Future<void> _addPackage(BuildContext context) async {
    final dateStr = visitDate.toIso8601String();
    final picked = await showPackagePickerSheet(context, dateStr);
    if (picked == null || !context.mounted) return;

    final provider = context.read<PackageProvider>();
    Package? validated;
    String? problem;
    final checked = await trySave(context, () async {
      final validation = await provider.validate(picked.id!, dateStr);
      if (validation.isValid) validated = validation.package;
      problem = validation.message;
    }, failure: 'The package could not be loaded. Please try again.');
    if (!checked || !context.mounted) return;
    final package = validated;
    if (package == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(problem ?? 'This package is not valid for the selected date.')),
      );
      return;
    }

    bill.applyPackage(package);
    onChanged();
  }

  Widget _serviceRow(Service service) {
    final line = bill.lineFor(service);
    return ServiceSelectRow(
      service: service,
      amount: line?.price,
      fixedAmount: line?.isPackageItem ?? false,
      onToggle: () {
        bill.toggle(service);
        onChanged();
      },
      onAmountChanged: (amount) {
        line?.price = amount;
        onChanged();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<CategoryProvider, ServiceProvider>(
      builder: (context, catProvider, svcProvider, _) {
        final services = svcProvider.allServices.where((s) => s.isActive).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StepHeader(
              'Add Services',
              Icons.spa_rounded,
              step: 1,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (context.shows(AppFeature.packages))
                    IconButton(
                      icon: const Icon(Icons.card_giftcard_rounded, color: AppColors.accent),
                      tooltip: 'Add Package',
                      onPressed: () => _addPackage(context),
                    ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_rounded, color: AppColors.primary),
                    tooltip: 'Add New Service',
                    onPressed: () => showServiceDialog(context, brief: true),
                  ),
                ],
              ),
            ),
            // Customer chip
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  const Icon(Icons.person_rounded, size: 16, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Text(
                    customer.name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: onChangeCustomer,
                    child: const Text('Change', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            if ((customer.allergies ?? '').isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.errorLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Allergies: ${customer.allergies}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: services.isEmpty
                  ? EmptyState(
                      title: 'No Services Yet',
                      subtitle: 'Add a service to start billing this customer',
                      icon: Icons.spa_rounded,
                      actionLabel: 'Add Service',
                      onAction: () => showServiceDialog(context, brief: true),
                    )
                  : CustomScrollView(
                      slivers: [
                        if (onRepeatLastVisit != null && bill.lines.isEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                              child: OutlinedButton.icon(
                                onPressed: onRepeatLastVisit,
                                icon: const Icon(Icons.replay_rounded, size: 18),
                                label: const Text('Repeat Last Visit'),
                              ),
                            ),
                          ),
                        SliverToBoxAdapter(
                          child: ServicePicker(
                            categories: catProvider.activeCategories,
                            services: services,
                            rowBuilder: _serviceRow,
                            sectionPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          ),
                        ),
                        if (bill.lines.isNotEmpty)
                          SliverToBoxAdapter(
                            child: BillSummary(
                              bill: bill,
                              visitDate: visitDate,
                              onChanged: onChanged,
                              onProceed: onProceed,
                            ),
                          ),
                        const SliverToBoxAdapter(child: SizedBox(height: 80)),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}
