import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    helpText: 'Last Day It Can Be Used',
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
          decoration: const InputDecoration(
            labelText: 'Can Be Used Until',
            suffixIcon: Icon(Icons.event_rounded, size: 20),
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

/// Such as for a price or a number of sessions.
class WholeNumberField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? helper;
  final bool isMoney;
  final int maxLength;
  final FormFieldValidator<String> validator;
  final ValueChanged<String> onChanged;
  const WholeNumberField({
    super.key,
    required this.controller,
    required this.label,
    this.helper,
    this.isMoney = false,
    this.maxLength = 7,
    required this.validator,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(maxLength),
        ],
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          helperMaxLines: 3,
          prefixText: isMoney ? '₹ ' : null,
        ),
        validator: validator,
        onChanged: onChanged,
      );
}
