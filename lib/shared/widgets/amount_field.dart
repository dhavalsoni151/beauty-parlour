import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/bill_math.dart';

/// A field for an amount that can't be more than [max]. More than that is
/// lowered to [max], and [limitMessage] says so beside the field.
class AmountField extends StatefulWidget {
  final String label;

  /// Shown as 0 only once it was typed. A change from outside, such as by a
  /// button, replaces what is in the field.
  final double amount;
  final double max;
  final String limitMessage;
  final bool isPercent;
  final TextStyle? style;
  final ValueChanged<double> onChanged;

  const AmountField({
    super.key,
    required this.label,
    required this.amount,
    required this.max,
    required this.limitMessage,
    this.isPercent = false,
    this.style,
    required this.onChanged,
  });

  @override
  State<AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<AmountField> {
  late final _ctrl = TextEditingController(text: _text(widget.amount));
  bool _wasLimited = false;

  String _text(double amount) {
    if (amount == 0) return '';
    // Rupees are whole, except on bills saved before totals were rounded.
    if (!widget.isPercent || amount == amount.roundToDouble()) return amount.toStringAsFixed(0);
    return '$amount';
  }

  double get _typed => double.tryParse(_ctrl.text) ?? 0;

  void _show(double amount) {
    final text = _text(amount);
    _ctrl.value = TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
  }

  void _onChanged(String _) {
    final typed = _typed;
    final isTooMuch = typed > widget.max;
    if (isTooMuch) _show(widget.max);
    setState(() => _wasLimited = isTooMuch);
    widget.onChanged(isTooMuch ? widget.max : typed);
  }

  @override
  void didUpdateWidget(AmountField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_typed == widget.amount || _ctrl.text == _text(widget.amount)) return;
    _show(widget.amount);
    _wasLimited = false;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _ctrl,
        style: widget.style,
        keyboardType: TextInputType.numberWithOptions(decimal: widget.isPercent),
        inputFormatters: [
          if (widget.isPercent) percentInputFormatter else FilteringTextInputFormatter.digitsOnly,
        ],
        decoration: InputDecoration(
          labelText: widget.label,
          prefixText: widget.isPercent ? null : '₹ ',
          suffixText: widget.isPercent ? '%' : null,
          errorText: _wasLimited ? widget.limitMessage : null,
          errorMaxLines: 2,
        ),
        onChanged: _onChanged,
      );
}
