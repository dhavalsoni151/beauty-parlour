import '../l10n/l10n.dart';
import '../utils/formatters.dart';
import 'message_template.dart';
import 'visit_models.dart';

/// Everything one customer still owes, over all their unpaid bills.
class CustomerDues {
  final int customerId;
  final String customerName;

  /// Oldest first.
  final List<Visit> bills;

  CustomerDues._(this.customerId, this.customerName, this.bills);

  factory CustomerDues.of(int customerId, List<Visit> pendingVisits) {
    final bills = pendingVisits.where((v) => v.customerId == customerId).toList()
      ..sort((a, b) => a.visitDate.compareTo(b.visitDate));
    return CustomerDues._(customerId, bills.first.customerName ?? tr('Customer'), bills);
  }

  double get total => bills.fold(0, (sum, v) => sum + v.pendingAmount);

  /// "15-Jan-2026", or "15-Jan-2026, 20-Jan-2026 and 02-Feb-2026".
  String get visitDates {
    final dates =
        bills.map((v) => AppFormatters.formatDate(DateTime.parse(v.visitDate))).toSet().toList();
    if (dates.length == 1) return dates.single;
    return tr('{dates} and {last}',
        {'dates': dates.take(dates.length - 1).join(', '), 'last': dates.last});
  }

  String message(String template, {required String parlourName}) =>
      MessageTemplate.fill(template, {
        'customer_name': customerName,
        'amount_due': AppFormatters.formatCurrencyExact(total),
        'visit_date': visitDates,
        'parlour_name': parlourName,
      });
}
