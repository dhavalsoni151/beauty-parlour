import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/app_feature.dart';
import '../../../core/models/customer_models.dart';
import '../../../core/models/package_models.dart';
import '../../../core/models/product.dart';
import '../../../core/providers/category_provider.dart';
import '../../../core/providers/customer_provider.dart';
import '../../../core/providers/package_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/design.dart';
import '../../../shared/widgets/load_and_save.dart';
import '../../../shared/widgets/service_dialog.dart';
import '../../../shared/widgets/service_picker.dart';
import '../../packages/package_picker_sheet.dart';
import '../bill_draft.dart';
import 'bill_products.dart';

/// Step 2 of a new visit: choose services, a package or products.
class ServicesStep extends StatelessWidget {
  final BillDraft bill;
  final Customer customer;
  final DateTime? lastVisitDate;
  final DateTime visitDate;

  /// Every product, with its stock.
  final List<Product> products;

  /// Called after [bill] was changed.
  final VoidCallback onChanged;
  final VoidCallback onChangeCustomer;

  /// Null when there is no earlier visit to repeat.
  final VoidCallback? onRepeatLastVisit;

  const ServicesStep({
    super.key,
    required this.bill,
    required this.customer,
    this.lastVisitDate,
    required this.visitDate,
    this.products = const [],
    required this.onChanged,
    required this.onChangeCustomer,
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
    }, failure: tr('The package could not be loaded. Please try again.'));
    if (!checked || !context.mounted) return;
    final package = validated;
    if (package == null) {
      showMessage(
        context,
        problem ?? tr('This package is not valid for the selected date.'),
      );
      return;
    }

    bill.applyPackage(package);
    onChanged();
  }

  /// What a prepaid package means for [service] on this bill.
  String? _packageNote(Service service, BillLine? line) {
    if (line?.isSession ?? false) return tr('Package session');
    final package = bill.packagesFor(service).firstOrNull;
    if (package == null || !package.isUsed) return null;
    final problem = bill.problemWith(package);
    if (problem != null) return tr('Package: {problem}', {'problem': problem});
    return line == null ? package.source.sessionsLabel : null;
  }

  Widget _row(BuildContext context, Service service, BillLine? line) =>
      ServiceSelectRow(
        key: ObjectKey(line?.service ?? service),
        service: service.copyWith(defaultPrice: bill.priceOf(service)),
        amount: line?.price,
        fixedAmount: line != null && (line.isPackageItem || line.isSession),
        note: [
          ?_packageNote(service, line),
          if (line != null) ...[
            if (line.isPackageItem) tr('In the package'),
            if (line.quantity > 1)
              '×${line.quantity} = ${AppFormatters.formatCurrency(line.total)}',
          ],
        ].join(', ').orNull,
        onToggle: () {
          if (bill.isEditing && (line?.isSession ?? false)) {
            showMessage(
              context,
              tr(
                'A package session paid for {service}. '
                'Cancel that payment on the bill to remove it.',
                {'service': service.name},
              ),
            );
            return;
          }
          line == null ? bill.toggle(service) : bill.remove(line);
          onChanged();
        },
        onAmountChanged: (amount) {
          line?.price = amount;
          onChanged();
        },
      );

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<CategoryProvider>().activeCategories;
    // Sessions that were sold can still be used after the service was hidden.
    final services = [
      for (final s in context.watch<ServiceProvider>().allServices)
        if (s.isActive || bill.packagesFor(s).isNotEmpty) s,
    ];
    void addService() => showServiceDialog(context, brief: true);
    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        _customerCard(context),
        ..._shortcuts(context),
        if (bill.package case final package?) ...[
          const SizedBox(height: AppSpace.m),
          _packageCard(context, package),
        ],
        if (bill.products.isNotEmpty) ...[
          const SizedBox(height: AppSpace.m),
          BillProductsCard(
            bill: bill,
            products: products,
            onChanged: onChanged,
          ),
        ],
        const SizedBox(height: AppSpace.m),
        if (services.isEmpty && bill.lines.isEmpty)
          EmptyState(
            title: tr('No Services Yet'),
            subtitle: tr('Add a service to start billing this customer'),
            icon: Icons.spa_rounded,
            actionLabel: tr('Add Service'),
            onAction: addService,
          )
        else ...[
          ServicePicker(
            categories: categories,
            services: services,
            rowBuilder: (service) =>
                _row(context, service, bill.lineFor(service)),
            chosen: [
              for (final line in bill.lines)
                (
                  serviceId: line.service.id,
                  row: _row(context, line.service, line),
                ),
            ],
            chosenLabel: tr('On this bill'),
          ),
          const SizedBox(height: AppSpace.s),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: addService,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(tr('Add New Service')),
            ),
          ),
        ],
      ],
    );
  }

  Widget get _changeCustomer =>
      TextButton(onPressed: onChangeCustomer, child: Text(tr('Change')));

  Widget _customerCard(BuildContext context) {
    final groups = context.watch<CustomerProvider>().groupNamesOf(customer.id);
    return AppCard(
    children: [
      Row(
        children: [
          InitialsAvatar(customer.name),
          const SizedBox(width: AppSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(customer.name, style: context.text.row),
                if (lastVisitDate != null)
                  Text(
                    tr('Last visit {lastVisitDate}', {
                      'lastVisitDate': AppFormatters.formatDate(lastVisitDate!),
                    }),
                    style: context.text.label,
                  )
                else if ((customer.phone ?? '').isNotEmpty)
                  Text(customer.phone!, style: context.text.label),
                if (groups.isNotEmpty) Text(groups, style: context.text.label),
                if (context.hasLargeText) _changeCustomer,
              ],
            ),
          ),
          if (!context.hasLargeText) _changeCustomer,
        ],
      ),
      if ((customer.allergies ?? '').isNotEmpty) ...[
        const SizedBox(height: AppSpace.s),
        Notice(
          tr('Allergies: {allergies}', {'allergies': customer.allergies}),
          tone: NoticeTone.problem,
        ),
      ],
      if (bill.prepaid.any((p) => p.isPackage && !bill.isEditing)) ...[
        const SizedBox(height: AppSpace.s),
        Notice(
          [
            for (final p in bill.prepaid)
              if (p.isPackage)
                tr(
                  '{serviceName} package: '
                  '{bill}',
                  {
                    'serviceName': p.source.serviceName,
                    'bill': bill.problemWith(p) ?? p.source.sessionsLabel,
                  },
                ),
          ].join('\n'),
        ),
      ],
    ],
  );
  }

  List<Widget> _shortcuts(BuildContext context) {
    final buttons = [
      if (onRepeatLastVisit != null && bill.lines.isEmpty)
        OutlinedButton.icon(
          onPressed: onRepeatLastVisit,
          icon: const Icon(Icons.replay_rounded, size: 20),
          label: Text(tr('Repeat Last')),
        ),
      if (context.shows(AppFeature.packages))
        OutlinedButton.icon(
          onPressed: () => _addPackage(context),
          icon: const Icon(Icons.card_giftcard_rounded, size: 20),
          label: Text(tr('Package')),
        ),
      if (context.shows(AppFeature.products) &&
          products.any((p) => p.isActive && p.price > 0))
        OutlinedButton.icon(
          onPressed: () async {
            final chosen = await showChooseProductSheet(context, products);
            if (chosen == null) return;
            bill.addProduct(chosen);
            onChanged();
          },
          icon: const Icon(Icons.inventory_2_rounded, size: 20),
          label: Text(tr('Product')),
        ),
    ];
    if (buttons.isEmpty) return const [];
    return [
      const SizedBox(height: AppSpace.m),
      // Three don't fit beside each other.
      if (buttons.length > 2) ...[
        ButtonRow(buttons.sublist(0, 2)),
        const SizedBox(height: AppSpace.s),
        ButtonRow(buttons.sublist(2)),
      ] else
        ButtonRow(buttons),
    ];
  }

  Widget _packageCard(BuildContext context, Package package) {
    final amounts = bill.packageAmounts(package);
    String money(double amount) => AppFormatters.formatCurrency(amount);
    return AppCard(
      divided: true,
      children: [
        AppRow(
          leading: Icon(
            Icons.card_giftcard_rounded,
            color: context.colors.textSecondary,
          ),
          title: package.name,
          subtitle: amounts.discount > 0
              ? tr('{charged} instead of {normal}', {
                  'charged': money(amounts.charged),
                  'normal': money(amounts.normal),
                })
              : money(amounts.charged),
          trailing: IconButton(
            icon: const Icon(Icons.close_rounded, size: 20),
            tooltip: tr('Remove Package'),
            onPressed: () {
              bill.removePackage();
              onChanged();
            },
          ),
        ),
      ],
    );
  }
}

/// The total so far and the way on. It belongs in [Scaffold.bottomNavigationBar],
/// so that messages appear above it.
class ServicesBar extends StatelessWidget {
  final BillDraft bill;
  final VoidCallback onProceed;
  const ServicesBar({super.key, required this.bill, required this.onProceed});

  @override
  Widget build(BuildContext context) => BottomActionBar(
    label: bill.servicesLabel,
    value: AppFormatters.formatCurrency(bill.total),
    button: ElevatedButton(
      onPressed: bill.isEmpty ? null : onProceed,
      child: Text(tr('Continue')),
    ),
  );
}

extension on String {
  String? get orNull => isEmpty ? null : this;
}
