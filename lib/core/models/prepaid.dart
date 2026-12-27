import 'visit_models.dart';

/// Money received before the service it pays for.
enum PrepaidKind {
  /// What the parlour owes a customer, such as an overpayment. One for each
  /// customer; it never expires.
  credit('Credit'),

  /// Received for one appointment.
  advance('Advance'),

  /// Several sessions of one service, sold together.
  package('Prepaid package'),

  /// Used by whoever has the code.
  voucher('Gift voucher');

  const PrepaidKind(this.label);
  final String label;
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

  /// Worked out by the database: what is left, and how many bills it paid.
  final double balance;
  final int uses;
  final String? customerName;

  const Prepaid({
    this.id,
    required this.kind,
    this.customerId,
    this.appointmentId,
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
    this.customerName,
  });

  factory Prepaid.fromMap(Map<String, dynamic> map) => Prepaid(
        id: map['id'] as int?,
        kind: PrepaidKind.fromString(map['kind'] as String),
        customerId: map['customer_id'] as int?,
        appointmentId: map['appointment_id'] as int?,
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
        customerName: map['customer_name'] as String?,
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'kind': kind.dbValue,
        'customer_id': customerId,
        'appointment_id': appointmentId,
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
  kept('Kept by the parlour');

  const PrepaidEntryType(this.label);
  final String label;
  String get dbValue => name.toUpperCase();
}

/// One line of the history of a [Prepaid], including the bills it paid.
class PrepaidLine {
  /// Null for a bill.
  final int? entryId;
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
    required this.date,
    required this.amount,
    required this.label,
    this.method,
    this.visitId,
    this.note,
    this.cancelReason,
  });

  bool get isCancelled => cancelReason != null;
}
