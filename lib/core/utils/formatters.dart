import 'package:intl/intl.dart';

/// A date without a time as stored, such as `2026-01-15`.
String isoDate(DateTime day) => DateFormat('yyyy-MM-dd').format(day);

/// The first and last day of the month of [day] as `MM-dd`, for birthdays.
(String, String) monthDays(DateTime day) => (
      DateFormat('MM-dd').format(DateTime(day.year, day.month, 1)),
      DateFormat('MM-dd').format(DateTime(day.year, day.month + 1, 0)),
    );

class AppFormatters {
  static final _currencyFormatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final _dateFormatter = DateFormat('dd-MMM-yyyy');
  static final _dateTimeFormatter = DateFormat('dd-MMM-yyyy hh:mm a');
  static final _monthYearFormatter = DateFormat('MMM yyyy');
  static final _dayMonthFormatter = DateFormat('dd MMM');
  static final _weekdayDateFormatter = DateFormat('EEEE, d MMMM');

  static String formatCurrency(double amount) {
    return _currencyFormatter.format(amount);
  }

  /// Shows paise when there are any, for balances left on older bills.
  static String formatCurrencyExact(double amount) =>
      amount == amount.roundToDouble()
          ? formatCurrency(amount)
          : '₹${amount.toStringAsFixed(2)}';

  static String formatDate(DateTime date) {
    return _dateFormatter.format(date);
  }

  static String formatDateTime(DateTime dateTime) {
    return _dateTimeFormatter.format(dateTime);
  }

  static String formatMonthYear(DateTime date) {
    return _monthYearFormatter.format(date);
  }

  /// An hour of the day from 0 to 23, such as `3 PM`.
  static String formatHour(int hour) => DateFormat('h a').format(DateTime(2000, 1, 1, hour));

  /// Such as `Sunday, 27 December`.
  static String formatWeekdayDate(DateTime date) => _weekdayDateFormatter.format(date);

  static String formatDayMonth(DateTime date) {
    return _dayMonthFormatter.format(date);
  }

  static String formatBirthDate(String? birthDate) {
    if (birthDate == null || birthDate.isEmpty) return 'Not set';
    try {
      final date = DateTime.parse(birthDate);
      return DateFormat('dd MMMM').format(date);
    } catch (e) {
      return birthDate;
    }
  }

  static String timeAgo(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inDays == 0) return 'Today';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    if (diff.inDays < 30) return '${(diff.inDays / 7).floor()} weeks ago';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()} months ago';
    return '${(diff.inDays / 365).floor()} years ago';
  }
}

class DateRange {
  final DateTime start;
  final DateTime end;
  final String label;

  const DateRange({required this.start, required this.end, required this.label});

  /// Exclusive upper bound: the midnight that starts the day AFTER [end].
  /// Reporting queries use a half-open interval `>= start AND < endExclusive`
  /// so nothing is missed at the midnight boundary (sub-second timestamps on
  /// the final day are still included).
  DateTime get endExclusive =>
      DateTime(end.year, end.month, end.day).add(const Duration(days: 1));

  /// The dates it covers, such as `01-Dec-2026 to 26-Dec-2026`.
  String get datesLabel {
    final first = AppFormatters.formatDate(start);
    final last = AppFormatters.formatDate(end);
    return first == last ? first : '$first to $last';
  }

  /// How often [weekday] (see [DateTime.weekday]) occurs in it.
  int countWeekday(int weekday) {
    final first = DateTime.utc(start.year, start.month, start.day);
    final days = DateTime.utc(end.year, end.month, end.day).difference(first).inDays + 1;
    final skipped = (weekday - first.weekday) % 7;
    return days <= skipped ? 0 : (days - skipped - 1) ~/ 7 + 1;
  }

  /// The period to compare this one with. A month or year so far is compared
  /// with the same days of the one before, and a full month with a full month.
  /// Other periods are compared with as many days just before them.
  DateRange get previous {
    final months = switch (label) {
      'This Month' || 'Last Month' => 1,
      'This Year' => 12,
      _ => 0,
    };
    if (months == 0) {
      // A week so far is compared with the same weekdays of the week before.
      final days = label == 'This Week'
          ? 7
          : DateTime.utc(end.year, end.month, end.day)
                    .difference(DateTime.utc(start.year, start.month, start.day))
                    .inDays +
                1;
      return DateRange(
        start: DateTime(start.year, start.month, start.day - days),
        end: DateTime(end.year, end.month, end.day - days),
        label: 'Previous',
      );
    }
    final lastDay = DateTime(end.year, end.month - months + 1, 0).day;
    final isMonthEnd = DateTime(end.year, end.month, end.day + 1).day == 1;
    return DateRange(
      start: DateTime(start.year, start.month - months, 1),
      end: DateTime(end.year, end.month - months,
          isMonthEnd || end.day > lastDay ? lastDay : end.day),
      label: 'Previous',
    );
  }

  static DateRange today() {
    final now = DateTime.now();
    return DateRange(
      start: DateTime(now.year, now.month, now.day),
      end: DateTime(now.year, now.month, now.day, 23, 59, 59),
      label: 'Today',
    );
  }

  static DateRange yesterday() {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    return DateRange(
      start: DateTime(yesterday.year, yesterday.month, yesterday.day),
      end: DateTime(yesterday.year, yesterday.month, yesterday.day, 23, 59, 59),
      label: 'Yesterday',
    );
  }

  static DateRange thisWeek() {
    final now = DateTime.now();
    final start = now.subtract(Duration(days: now.weekday - 1));
    return DateRange(
      start: DateTime(start.year, start.month, start.day),
      end: DateTime(now.year, now.month, now.day, 23, 59, 59),
      label: 'This Week',
    );
  }

  static DateRange thisMonth() {
    final now = DateTime.now();
    return DateRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month, now.day, 23, 59, 59),
      label: 'This Month',
    );
  }

  static DateRange lastMonth() {
    final now = DateTime.now();
    final firstOfThisMonth = DateTime(now.year, now.month, 1);
    final firstOfLastMonth = DateTime(firstOfThisMonth.year, firstOfThisMonth.month - 1, 1);
    final lastOfLastMonth = firstOfThisMonth.subtract(const Duration(days: 1));
    return DateRange(
      start: firstOfLastMonth,
      end: DateTime(lastOfLastMonth.year, lastOfLastMonth.month, lastOfLastMonth.day, 23, 59, 59),
      label: 'Last Month',
    );
  }

  static DateRange thisYear() {
    final now = DateTime.now();
    return DateRange(
      start: DateTime(now.year, 1, 1),
      end: DateTime(now.year, now.month, now.day, 23, 59, 59),
      label: 'This Year',
    );
  }

  static DateRange custom(DateTime start, DateTime end) {
    return DateRange(
      start: DateTime(start.year, start.month, start.day),
      end: DateTime(end.year, end.month, end.day, 23, 59, 59),
      label: 'Custom',
    );
  }
}

/// `2.5`, or `2` without decimals that say nothing.
String plainNumber(double value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
