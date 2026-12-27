import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../models/visit_models.dart';

/// Discount and total for a bill. The total is in whole rupees, the discount is
/// never more than [subtotal], and `subtotal - discount == total` whenever there
/// is a discount.
///
/// [alreadyPaid] matters only when editing a bill. Bills saved before totals
/// were rounded can have paise in the amount paid; if the rounded total is
/// within a rupee of it, the bill counts as settled at the amount paid, so that
/// editing never creates a few paise of debt.
({double discount, double total}) billTotals({
  required double subtotal,
  required DiscountType type,
  required double value,
  double alreadyPaid = 0,
}) {
  final limited = limitDiscountValue(type, value, subtotal);
  final raw = type == DiscountType.percent ? subtotal * limited / 100 : limited;
  var total = (subtotal - raw).roundToDouble();
  if ((total - alreadyPaid).abs() < 1) total = alreadyPaid;
  final discount = raw > 0 ? (subtotal - total).clamp(0.0, subtotal) : 0.0;
  return (discount: discount, total: total);
}

/// The discount as entered, limited to 100% or to the bill's [subtotal].
double limitDiscountValue(DiscountType type, double value, double subtotal) {
  if (!value.isFinite || value <= 0) return 0;
  return math.min(value, type == DiscountType.percent ? 100.0 : subtotal);
}

/// What a bill of [total] earns the customer at [percent], in whole rupees.
double rewardFor(double total, double? percent) =>
    percent == null ? 0 : (total * percent / 100).roundToDouble();

/// The whole-rupee amount to suggest for clearing [pending].
double amountToClear(double pending) => math.max(1.0, pending.roundToDouble());

/// Applies a whole-rupee payment to a [pending] balance. Paying the suggested
/// amount or more clears the balance exactly, including any paise left on
/// bills saved before totals were rounded.
({double amount, double pending}) applyPayment(double entered, double pending) =>
    entered >= amountToClear(pending)
        ? (amount: pending, pending: 0.0)
        : (amount: entered, pending: pending - entered);

/// Message for an amount that can't be received, or null if it is fine.
String? validatePayment(String? text) {
  final value = double.tryParse(text ?? '');
  return value == null || value <= 0 ? tr('Enter valid amount') : null;
}

/// Accepts 0 to 100 with up to two decimals. Anything else typed is ignored.
final percentInputFormatter = TextInputFormatter.withFunction((oldValue, newValue) {
  final valid = RegExp(r'^\d*\.?\d{0,2}$').hasMatch(newValue.text) &&
      (double.tryParse(newValue.text) ?? 0) <= 100;
  return valid ? newValue : oldValue;
});
