import 'dart:math';

import '../l10n/l10n.dart';
import '../utils/formatters.dart';
import 'visit_models.dart';

/// Money received before the service it pays for.
enum PrepaidKind {
  /// What the parlour owes a customer, such as an overpayment. One for each
  /// customer; it never expires.
  credit('Credit'),

  /// Received for one appointment.
  advance('Advance'),

  /// Received for a bridal booking, for the bills of any of its events.
  booking('Booking advance'),

  /// Several sessions of one service, sold together.
  package('Prepaid package'),

  /// Used by whoever has the code.
  voucher('Gift voucher');

  const PrepaidKind(this._label);
  final String _label;
  String get label => tr(_label);
  String get dbValue => name.toUpperCase();

  static PrepaidKind fromString(String s) =>
      PrepaidKind.values.firstWhere((k) => k.dbValue == s, orElse: () => PrepaidKind.credit);
}

/// A sum of prepaid money. What is left of it is always worked out from its
/// entries and the bills it paid, never stored.
class Prepaid {
  final int? id;
  final PrepaidKind kind;

  /// Null for a voucher bought by someone who isn't a customer.
  final int? customerId;
  final int? appointmentId;
  final int? bookingId;

  /// A voucher's code and who bought it.
  final String? code;
  final String? buyer;

  /// What a package is for. The name is as it was when it was sold.
  final int? serviceId;
  final String? serviceName;
  final int? sessions;

  /// The full price of a package, or the value of a voucher.
  final double? price;

  /// The last day it can be used, as yyyy-MM-dd; null when it never expires.
  final String? expiryDate;
  final String createdDate;

  /// Worked out by the database: what is left, how many bills it paid, and how
  /// much of them.
  final double balance;
  final int uses;
  final double used;

  /// A package that was ended early. No more sessions can be used.
  final bool isEnded;
  final String? customerName;

  const Prepaid({
    this.id,
    required this.kind,
    this.customerId,
    this.appointmentId,
    this.bookingId,
    this.code,
    this.buyer,
    this.serviceId,
    this.serviceName,
    this.sessions,
    this.price,
    this.expiryDate,
    required this.createdDate,
    this.balance = 0,
    this.uses = 0,
    this.used = 0,
    this.isEnded = false,
    this.customerName,
  });

  factory Prepaid.fromMap(Map<String, dynamic> map) => Prepaid(
        id: map['id'] as int?,
        kind: PrepaidKind.fromString(map['kind'] as String),
        customerId: map['customer_id'] as int?,
        appointmentId: map['appointment_id'] as int?,
        bookingId: map['booking_id'] as int?,
        code: map['code'] as String?,
        buyer: map['buyer'] as String?,
        serviceId: map['service_id'] as int?,
        serviceName: map['service_name'] as String?,
        sessions: map['sessions'] as int?,
        price: (map['price'] as num?)?.toDouble(),
        expiryDate: map['expiry_date'] as String?,
        createdDate: map['created_date'] as String,
        balance: (map['balance'] as num? ?? 0).toDouble(),
        uses: map['uses'] as int? ?? 0,
        used: (map['used'] as num? ?? 0).toDouble(),
        isEnded: (map['is_ended'] as int? ?? 0) > 0,
        customerName: map['customer_name'] as String?,
      );

  // ── Packages ─────────────────────────────────────────────────────────────

  /// Given and not used yet, whether or not they are paid for.
  int get sessionsLeft => isEnded ? 0 : ((sessions ?? 0) - uses).clamp(0, sessions ?? 0);

  /// What is still to be paid for a package. It isn't a debt: only sessions that
  /// are paid for can be used.
  double get unpaid => isEnded ? 0 : ((price ?? 0) - used - balance).clamp(0, double.infinity);

  /// What the next session puts on the bill. The last one takes what is left of
  /// the price, so that all of them together come to exactly that.
  double get sessionValue => switch (sessionsLeft) {
        0 => 0,
        1 => price! - used,
        _ => (price! / sessions!).floorToDouble(),
      };

  bool isExpiredOn(String date) =>
      expiryDate != null && date.substring(0, 10).compareTo(expiryDate!) > 0;

  /// Such as `3 of 5 sessions left`.
  String get sessionsLabel =>
      isEnded
      ? tr('Ended')
      : sessions == 1
          ? tr('{sessionsLeft} of 1 session left', {'sessionsLeft': sessionsLeft})
          : tr('{sessionsLeft} of {sessions} sessions left',
              {'sessionsLeft': sessionsLeft, 'sessions': sessions});

  // ── Vouchers ─────────────────────────────────────────────────────────────

  /// Without 0, O, 1, I and L, which are easy to mix up.
  static const _codeLetters = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';

  /// A code no one can guess from another, such as `7KQ4XW2M`.
  static String newCode() {
    final random = Random.secure();
    return [for (var i = 0; i < 8; i++) _codeLetters[random.nextInt(_codeLetters.length)]].join();
  }

  /// A typed code as it is stored, whatever its case, spaces and dashes.
  static String normaliseCode(String typed) =>
      typed.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  /// The code in two halves, which is easier to read out.
  String get codeLabel => '${code!.substring(0, 4)}-${code!.substring(4)}';

  String? get buyerName => customerName ?? buyer;

  // ── Use ──────────────────────────────────────────────────────────────────

  /// Why this, or the next session of a package, can't be used on [date]. Null
  /// when it can.
  String? problemOn(String date) {
    final isPackage = kind == PrepaidKind.package;
    if (!isPackage && kind != PrepaidKind.voucher) return null;
    if (isEnded) return tr('This package was ended.');
    if (isPackage && sessionsLeft == 0) return tr('All sessions are used.');
    if (!isPackage && balance < 0.01) return tr('Nothing is left on this voucher.');
    if (isExpiredOn(date)) {
      return tr('It expired on {dateTime}.',
          {'dateTime': AppFormatters.formatDate(DateTime.parse(expiryDate!))});
    }
    if (!isPackage) return null;
    final missing = sessionValue - balance;
    if (missing >= 0.01) {
      return tr('{missing} more must be paid for the next session.',
          {'missing': AppFormatters.formatCurrency(missing)});
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'kind': kind.dbValue,
        'customer_id': customerId,
        'appointment_id': appointmentId,
        'booking_id': bookingId,
        'code': code,
        'buyer': buyer,
        'service_id': serviceId,
        'service_name': serviceName,
        'sessions': sessions,
        'price': price,
        'expiry_date': expiryDate,
        'created_date': createdDate,
      };
}

/// Why prepaid money was added or taken away. Paying a bill isn't here: that is
/// a [Payment] with a [Payment.prepaidId].
enum PrepaidEntryType {
  received('Received'),
  refunded('Given back'),

  /// Between two sums of the same customer. No money changes hands.
  moved('Moved'),

  /// Not given back after a cancelled appointment.
  kept('Kept by the parlour'),

  /// A package ended before all of it was used. The amount is what was neither
  /// used nor given back.
  ended('Ended');

  const PrepaidEntryType(this._label);
  final String _label;
  String get label => tr(_label);
  String get dbValue => name.toUpperCase();
}

/// One line of the history of a [Prepaid], including the bills it paid.
class PrepaidLine {
  /// Null for a bill.
  final int? entryId;
  final PrepaidEntryType? type;
  final String date;

  /// Above zero when it was added.
  final double amount;
  final String label;
  final PaymentMethod? method;
  final int? visitId;
  final String? note;
  final String? cancelReason;

  const PrepaidLine({
    this.entryId,
    this.type,
    required this.date,
    required this.amount,
    required this.label,
    this.method,
    this.visitId,
    this.note,
    this.cancelReason,
  });

  bool get isCancelled => cancelReason != null;

  /// What a bill added goes with that bill, and moved money has two sides.
  bool get canCancel =>
      !isCancelled &&
      entryId != null &&
      visitId == null &&
      (method != null || type == PrepaidEntryType.ended);
}
