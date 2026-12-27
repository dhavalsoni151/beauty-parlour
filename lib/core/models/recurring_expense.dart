import '../l10n/l10n.dart';
import '../utils/formatters.dart';
import 'visit_models.dart';

enum ExpenseRepeat {
  weekly('WEEKLY', 'Every week'),
  monthly('MONTHLY', 'Every month'),
  yearly('YEARLY', 'Every year');

  const ExpenseRepeat(this.dbValue, this._label);
  final String dbValue;
  final String _label;
  String get label => tr(_label);

  static ExpenseRepeat fromString(String? s) =>
      values.firstWhere((r) => r.dbValue == s, orElse: () => monthly);
}

/// An expense that comes back, such as rent. It is only a reminder: nothing is
/// recorded until the user adds each one.
class RecurringExpense {
  final int? id;
  final int categoryId;
  final String description;

  /// The usual amount, which can be changed each time.
  final double amount;
  final PaymentMethod paymentMethod;
  final ExpenseRepeat repeat;

  /// The day it repeats on. Kept apart from [nextDate], so that an expense of
  /// the 31st goes back to the 31st after a shorter month.
  final DateTime startDate;

  /// The first date not yet added or skipped.
  final DateTime nextDate;
  final String? categoryName;

  const RecurringExpense({
    this.id,
    required this.categoryId,
    required this.description,
    required this.amount,
    this.paymentMethod = PaymentMethod.cash,
    this.repeat = ExpenseRepeat.monthly,
    required this.startDate,
    required this.nextDate,
    this.categoryName,
  });

  /// The date after [nextDate].
  DateTime get followingDate {
    if (repeat == ExpenseRepeat.weekly) {
      return DateTime(nextDate.year, nextDate.month, nextDate.day + 7);
    }
    final month = nextDate.month + (repeat == ExpenseRepeat.yearly ? 12 : 1);
    final lastDay = DateTime(nextDate.year, month + 1, 0).day;
    return DateTime(nextDate.year, month, startDate.day > lastDay ? lastDay : startDate.day);
  }

  factory RecurringExpense.fromMap(Map<String, dynamic> map) => RecurringExpense(
        id: map['id'] as int?,
        categoryId: map['expense_category_id'] as int,
        description: map['description'] as String,
        amount: (map['amount'] as num).toDouble(),
        paymentMethod: PaymentMethodX.fromString(map['payment_method'] as String? ?? ''),
        repeat: ExpenseRepeat.fromString(map['repeat_every'] as String?),
        startDate: DateTime.parse(map['start_date'] as String),
        nextDate: DateTime.parse(map['next_date'] as String),
        categoryName: map['category_name'] as String?,
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'expense_category_id': categoryId,
        'description': description,
        'amount': amount,
        'payment_method': paymentMethod.dbValue,
        'repeat_every': repeat.dbValue,
        'start_date': isoDate(startDate),
        'next_date': isoDate(nextDate),
      };
}
