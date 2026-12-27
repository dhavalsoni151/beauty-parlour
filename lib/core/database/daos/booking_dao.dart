import '../../l10n/l10n.dart';
import '../../models/booking.dart';
import '../app_database.dart';
import 'db_exceptions.dart';
import 'prepaid_dao.dart';

/// Bridal bookings. Their events are appointments, saved by AppointmentDao, and
/// money received for them is in PrepaidDao.
class BookingDao {
  static final _select = '''
    SELECT b.*, c.name AS customer_name,
      (SELECT COUNT(*) FROM appointments a WHERE a.booking_id = b.id) AS events,
      (SELECT COUNT(*) FROM appointments a
        WHERE a.booking_id = b.id AND a.status = 'PENDING') AS pending,
      (SELECT MIN(a.appointment_date) FROM appointments a
        WHERE a.booking_id = b.id AND a.status = 'PENDING') AS next_date,
      (SELECT COALESCE(SUM(s.total), 0) FROM appointments a
        JOIN appointment_services s ON s.appointment_id = a.id
        WHERE a.booking_id = b.id AND a.status = 'PENDING') AS planned,
      ${_bills('final_total')} AS billed,
      ${_bills('total_paid')} AS paid,
      ${_bills('pending_amount')} AS owed,
      ${PrepaidDao.heldFor('b')}
    FROM bookings b JOIN customers c ON c.id = b.customer_id''';

  /// Cancelling a bill also takes it off its appointment, so these all count.
  static String _bills(String column) => '''
      (SELECT COALESCE(SUM(v.$column), 0) FROM appointments a
        JOIN visits v ON v.id = a.visit_id WHERE a.booking_id = b.id)''';

  /// The next to happen first, then those with nothing to come, latest first.
  Future<List<Booking>> getAll({int? customerId}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      $_select WHERE ?1 IS NULL OR b.customer_id = ?1
      ORDER BY next_date IS NULL, next_date, b.id DESC
    ''', [customerId]);
    return rows.map(Booking.fromMap).toList();
  }

  Future<Booking?> get(int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('$_select WHERE b.id = ?', [id]);
    return rows.isEmpty ? null : Booking.fromMap(rows.first);
  }

  /// Adds [booking], or changes its name and notes. Its customer stays.
  Future<int> save(Booking booking) async {
    final db = await AppDatabase.instance.database;
    if (booking.id == null) return db.insert('bookings', booking.toMap());
    await db.update('bookings', {'name': booking.name, 'notes': booking.notes},
        where: 'id = ?', whereArgs: [booking.id]);
    return booking.id!;
  }

  /// Only for one added by mistake, without events or money.
  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      if (await isLinked(txn, 'booking_id', id, const ['appointments', 'prepaid'])) {
        throw InUseException(tr('This booking has events or payments, so it cannot be deleted. '
            'Cancel its events instead.'));
      }
      await txn.delete('bookings', where: 'id = ?', whereArgs: [id]);
    });
  }
}
