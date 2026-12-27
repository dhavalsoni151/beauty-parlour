import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';

/// Packages and vouchers can be used for a year unless another date is chosen.
DateTime oneYearFrom(DateTime date) => DateTime(date.year + 1, date.month, date.day);

/// Asks for the last day something can be used. Null if the user went back.
Future<DateTime?> pickExpiry(BuildContext context, DateTime date) {
  final today = DateUtils.dateOnly(DateTime.now());
  return showDatePicker(
    context: context,
    initialDate: date.isBefore(today) ? today : date,
    firstDate: today,
    lastDate: DateTime(today.year + 10, today.month, today.day),
    helpText: tr('Last Day It Can Be Used'),
  );
}

class ExpiryField extends StatelessWidget {
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  const ExpiryField({super.key, required this.date, required this.onChanged});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () async {
          final picked = await pickExpiry(context, date);
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: tr('Can Be Used Until'),
            suffixIcon: const Icon(Icons.event_rounded, size: 20),
          ),
          child: Text(AppFormatters.formatDate(date)),
        ),
      );
}

class MethodChips extends StatelessWidget {
  final PaymentMethod method;
  final ValueChanged<PaymentMethod> onChanged;
  const MethodChips({super.key, required this.method, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: AppSpace.s,
        children: [
          for (final m in PaymentMethodX.all)
            ChoiceChip(
                label: Text(m.label), selected: m == method, onSelected: (_) => onChanged(m)),
        ],
      );
}
