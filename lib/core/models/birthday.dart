import '../l10n/l10n.dart';
import '../utils/formatters.dart';
import 'customer_models.dart';
import 'message_template.dart';

/// A customer's birthday today or in the next few days.
class Birthday {
  /// How many days ahead birthdays are shown.
  static const daysAhead = 7;

  final Customer customer;
  final DateTime date;
  final int daysLeft;

  const Birthday._(this.customer, this.date, this.daysLeft);

  /// The birthdays to greet, soonest first. [lastGreeted] holds when each
  /// customer was last sent a birthday message.
  static List<Birthday> upcoming(
    List<Customer> customers,
    Map<int, DateTime> lastGreeted, {
    required DateTime now,
  }) {
    final found = <Birthday>[];
    for (final customer in customers) {
      final born = DateTime.tryParse(customer.birthDate ?? '');
      if (born == null) continue;
      // In UTC every day has 24 hours, so days can be counted exactly.
      final today = DateTime.utc(now.year, now.month, now.day);
      var date = _inYear(born, today.year);
      if (date.isBefore(today)) date = _inYear(born, today.year + 1);
      final daysLeft = date.difference(today).inDays;
      if (daysLeft > daysAhead) continue;

      // A greeting is for this birthday if it was sent once this birthday could
      // be shown. Comparing years would go wrong around New Year.
      final greeted = lastGreeted[customer.id];
      final shownFrom = DateTime(date.year, date.month, date.day - daysAhead);
      if (greeted != null && !greeted.isBefore(shownFrom)) continue;
      found.add(Birthday._(customer, DateTime(date.year, date.month, date.day), daysLeft));
    }
    return found..sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
  }

  /// 29 February is kept on 28 February in other years.
  static DateTime _inYear(DateTime born, int year) {
    final date = DateTime.utc(year, born.month, born.day);
    return date.month == born.month ? date : DateTime.utc(year, born.month + 1, 0);
  }

  String get when => switch (daysLeft) {
        0 => tr('Today'),
        1 => tr('Tomorrow'),
        _ => tr('In {daysLeft} days, {date}',
            {'daysLeft': daysLeft, 'date': AppFormatters.formatDayMonth(date)}),
      };

  /// Lines about the offer or its last day are left out when there is none.
  String message(
    String template, {
    required String parlourName,
    required String offer,
    required int? offerDays,
  }) {
    final hasOffer = offer.isNotEmpty;
    final expires = hasOffer && offerDays != null;
    final lines = template.split('\n').where((line) =>
        (hasOffer || !line.contains('{offer}')) && (expires || !line.contains('{offer_expiry}')));
    return MessageTemplate.fill(lines.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n'), {
      'customer_name': customer.name,
      'offer': offer,
      if (expires)
        'offer_expiry':
            AppFormatters.formatDate(DateTime(date.year, date.month, date.day + offerDays)),
      'parlour_name': parlourName,
    }).trim();
  }
}
