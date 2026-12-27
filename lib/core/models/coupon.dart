import '../l10n/l10n.dart';
import '../utils/formatters.dart';
import 'visit_models.dart';

/// A code that gives a discount on a bill.
class Coupon {
  final int? id;
  final String code;
  final DiscountType type;
  final double value;

  /// Dates such as `2026-01-15`. Both days are included.
  final String startDate;
  final String expiryDate;

  /// The smallest bill, before the discount, that it can be used on.
  final double minBill;

  /// How many bills can use it, or null for any number.
  final int? usageLimit;
  final bool isActive;
  final String createdDate;

  /// Bills that use it, leaving out cancelled ones. Filled in when listed.
  final int used;

  const Coupon({
    this.id,
    required this.code,
    required this.type,
    required this.value,
    required this.startDate,
    required this.expiryDate,
    this.minBill = 0,
    this.usageLimit,
    this.isActive = true,
    required this.createdDate,
    this.used = 0,
  });

  factory Coupon.fromMap(Map<String, dynamic> map) => Coupon(
        id: map['id'] as int,
        code: map['code'] as String,
        type: DiscountTypeX.fromString(map['discount_type'] as String),
        value: (map['discount_value'] as num).toDouble(),
        startDate: map['start_date'] as String,
        expiryDate: map['expiry_date'] as String,
        minBill: (map['min_bill'] as num).toDouble(),
        usageLimit: map['usage_limit'] as int?,
        isActive: map['is_active'] == 1,
        createdDate: map['created_date'] as String,
        used: map['used'] as int? ?? 0,
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'code': code,
        'discount_type': type.dbValue,
        'discount_value': value,
        'start_date': startDate,
        'expiry_date': expiryDate,
        'min_bill': minBill,
        'usage_limit': usageLimit,
        'is_active': isActive ? 1 : 0,
        'created_date': createdDate,
      };

  /// Codes are compared without regard to case or spaces around them.
  static String normalise(String code) => code.trim().toUpperCase();

  /// Such as `10% off` or `₹200 off`.
  String get offer => type == DiscountType.percent
      ? tr('{value}% off', {'value': value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')})
      : tr('{amount} off', {'amount': AppFormatters.formatCurrency(value)});

  /// Why it can't go on a new bill of [subtotal] made on [date], or null if it
  /// can.
  String? problemFor({required String date, required double subtotal}) {
    final day = date.substring(0, 10);
    String show(String d) => AppFormatters.formatDate(DateTime.parse(d));
    if (!isActive) return tr('Coupon {code} is not active.', {'code': code});
    if (day.compareTo(startDate) < 0) {
      return tr('Coupon {code} starts on {startDate}.',
        {'code': code, 'startDate': show(startDate)});
    }
    if (day.compareTo(expiryDate) > 0) {
      return tr('Coupon {code} ended on {expiryDate}.',
        {'code': code, 'expiryDate': show(expiryDate)});
    }
    if (usageLimit != null && used >= usageLimit!) {
      return tr('Coupon {code} has been used up.',
        {'code': code});
    }
    return minBillProblem(subtotal);
  }

  String? minBillProblem(double subtotal) => subtotal < minBill
      ? tr('Coupon {code} needs a bill of at least {minBill}.',
          {'code': code, 'minBill': AppFormatters.formatCurrency(minBill)})
      : null;
}
