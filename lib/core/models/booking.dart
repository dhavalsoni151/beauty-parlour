/// One booking with several events, such as a wedding. Each event is an
/// appointment with this booking's id, so the money below is worked out from
/// its appointments and their bills.
class Booking {
  final int? id;
  final int customerId;

  /// Such as `Wedding`.
  final String name;
  final String? notes;
  final String createdDate;

  // Worked out by the database.
  final String? customerName;
  final int events;

  /// Events still to come, and the first of them.
  final int pending;
  final String? nextDate;

  /// Agreed for the events still to come, and billed for the others.
  final double planned;
  final double billed;

  /// Paid on those bills, and still to be paid on them.
  final double paid;
  final double owed;

  /// Received for the booking and not used by a bill yet.
  final double held;

  const Booking({
    this.id,
    required this.customerId,
    required this.name,
    this.notes,
    required this.createdDate,
    this.customerName,
    this.events = 0,
    this.pending = 0,
    this.nextDate,
    this.planned = 0,
    this.billed = 0,
    this.paid = 0,
    this.owed = 0,
    this.held = 0,
  });

  /// The price of all its events. An event that was cancelled or missed doesn't
  /// count.
  double get agreed => planned + billed;
  double get received => paid + held;
  double get stillToPay => (planned + owed - held).clamp(0, double.infinity);

  /// Whether something is still to happen or to be settled.
  bool get isOpen => events == 0 || pending > 0 || held >= 1 || owed > 0;

  factory Booking.fromMap(Map<String, dynamic> map) => Booking(
        id: map['id'] as int?,
        customerId: map['customer_id'] as int,
        name: map['name'] as String,
        notes: map['notes'] as String?,
        createdDate: map['created_date'] as String,
        customerName: map['customer_name'] as String?,
        events: map['events'] as int? ?? 0,
        pending: map['pending'] as int? ?? 0,
        nextDate: map['next_date'] as String?,
        planned: (map['planned'] as num? ?? 0).toDouble(),
        billed: (map['billed'] as num? ?? 0).toDouble(),
        paid: (map['paid'] as num? ?? 0).toDouble(),
        owed: (map['owed'] as num? ?? 0).toDouble(),
        held: (map['held'] as num? ?? 0).toDouble(),
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'customer_id': customerId,
        'name': name,
        'notes': notes,
        'created_date': createdDate,
      };
}
