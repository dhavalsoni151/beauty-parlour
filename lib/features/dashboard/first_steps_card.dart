import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

/// What a new parlour does first, until all of it is done or it is hidden.
class FirstStepsCard extends StatelessWidget {
  final void Function(String route) onOpen;
  const FirstStepsCard({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    if (!settings.showsFirstSteps) return const SizedBox.shrink();
    final steps = [
      (tr('Add a service'), '/categories',
          context.watch<ServiceProvider>().allServices.isNotEmpty),
      (tr('Add a customer'), '/customer/new',
          context.watch<CustomerProvider>().allCustomers.isNotEmpty),
      (tr('Make a bill'), '/new-visit', context.watch<VisitProvider>().visits.isNotEmpty),
      (tr('Make a backup'), '/backup-restore', settings.lastBackupAt != null),
    ];
    if (steps.every((s) => s.$3)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: tr('Getting started'),
            action: tr('Hide'),
            onAction: () => trySave(context, settings.hideFirstSteps),
          ),
          const SizedBox(height: AppSpace.s),
          AppCard(divided: true, children: [
            for (final (title, route, isDone) in steps)
              AppRow(
                leading: Icon(
                  isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  color: isDone ? context.colors.success : context.colors.textSecondary,
                ),
                title: title,
                subtitle: isDone ? tr('Done') : null,
                onTap: isDone ? null : () => onOpen(route),
              ),
          ]),
        ],
      ),
    );
  }
}
