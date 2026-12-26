import 'appointment_models.dart';

/// A customer waiting for a free time between two dates.
class WaitingEntry {
  final int? id;
  final int customerId;

  /// Dates such as `2026-01-15`. Both days are included.
  final String fromDate;
  final String toDate;
  final String notes;
  final String createdDate;
  final String customerName;
  final String? customerPhone;

  /// Ids of the wanted services, with their names when they were added.
  final Map<int, String> services;

  const WaitingEntry({
    this.id,
    required this.customerId,
    required this.fromDate,
    required this.toDate,
    this.notes = '',
    required this.createdDate,
    this.customerName = '',
    this.customerPhone,
    this.services = const {},
  });

  factory WaitingEntry.fromMap(Map<String, dynamic> map, Map<int, String> services) =>
      WaitingEntry(
        id: map['id'] as int,
        customerId: map['customer_id'] as int,
        fromDate: map['from_date'] as String,
        toDate: map['to_date'] as String,
        notes: map['notes'] as String? ?? '',
        createdDate: map['created_date'] as String,
        customerName: map['customer_name'] as String? ?? '',
        customerPhone: map['customer_phone'] as String?,
        services: services,
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'customer_id': customerId,
        'from_date': fromDate,
        'to_date': toDate,
        'notes': notes,
        'created_date': createdDate,
      };

  String get serviceNames => services.values.join(', ');

  bool wants(String date) => fromDate.compareTo(date) <= 0 && toDate.compareTo(date) >= 0;

  /// The first of [freed] on a wanted date. The customer who gave a time up
  /// isn't offered it.
  Appointment? match(List<Appointment> freed) =>
      freed.where((a) => a.customerId != customerId && wants(a.appointmentDate)).firstOrNull;
}
