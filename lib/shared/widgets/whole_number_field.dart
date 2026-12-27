import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Such as for a price or a number of sessions.
class WholeNumberField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? helper;
  final bool isMoney;
  final int maxLength;
  final bool autofocus;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  const WholeNumberField({
    super.key,
    required this.controller,
    required this.label,
    this.helper,
    this.isMoney = false,
    this.maxLength = 7,
    this.autofocus = false,
    this.validator,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        autofocus: autofocus,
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
