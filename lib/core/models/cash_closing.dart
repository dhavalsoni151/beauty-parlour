/// The cash counted at the end of a day, with the figures it was checked against.
class CashClosing {
  /// yyyy-MM-dd. A day is closed at most once; closing it again replaces this.
  final String date;
  final double openingCash;

  /// Cash payments and cash expenses of the day, as they were when it was closed.
  final double cashReceived;
  final double cashSpent;
  final double countedCash;
  final String note;

  const CashClosing({
    required this.date,
    required this.openingCash,
    required this.cashReceived,
    required this.cashSpent,
    required this.countedCash,
    this.note = '',
  });

  /// Coins under a rupee aren't counted, so this is in whole rupees.
  static double expected(double opening, double received, double spent) =>
      (opening + received - spent).roundToDouble();

  double get expectedCash => expected(openingCash, cashReceived, cashSpent);

  /// Above 0 when there was more cash than expected, below 0 when there was less.
  double get difference => countedCash - expectedCash;

  factory CashClosing.fromMap(Map<String, dynamic> map) => CashClosing(
        date: map['closing_date'] as String,
        openingCash: (map['opening_cash'] as num).toDouble(),
        cashReceived: (map['cash_received'] as num).toDouble(),
        cashSpent: (map['cash_spent'] as num).toDouble(),
        countedCash: (map['counted_cash'] as num).toDouble(),
        note: map['note'] as String? ?? '',
      );

  Map<String, dynamic> toMap() => {
        'closing_date': date,
        'opening_cash': openingCash,
        'cash_received': cashReceived,
        'cash_spent': cashSpent,
        'expected_cash': expectedCash,
        'counted_cash': countedCash,
        'difference': difference,
        'note': note,
      };
}

/// The cash records of one day as they are now.
class CashDay {
  final String date;
  final double cashReceived;
  final double cashSpent;

  /// Null while the day isn't closed.
  final CashClosing? closing;

  /// The latest closing before this day. Its counted cash is where this day
  /// starts, unless the user says otherwise.
  final CashClosing? previous;

  const CashDay({
    required this.date,
    required this.cashReceived,
    required this.cashSpent,
    this.closing,
    this.previous,
  });

  /// True when a cash payment or expense of this day was added, changed or
  /// removed after it was closed.
  bool get changedSinceClosing {
    final closed = closing;
    return closed != null &&
        ((closed.cashReceived - cashReceived).abs() >= 0.01 ||
            (closed.cashSpent - cashSpent).abs() >= 0.01);
  }
}
