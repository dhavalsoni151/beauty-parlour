import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';
import '../app_database.dart';
import '../../models/appointment_models.dart';
import 'db_exceptions.dart';
import 'prepaid_dao.dart';

class AppointmentDao {
  Future<List<Appointment>> getAll({
    DateTime? date,
    String? startDate,
    String? endDate,
    int? customerId,
    int? bookingId,
    AppointmentStatus? status,
  }) async {
    final db = await AppDatabase.instance.database;
    final wheres = <String>[];
    final args = <dynamic>[];

    if (date != null) {
      wheres.add('a.appointment_date = ?');
      args.add(_dateOnly(date));
    }
    if (startDate != null) {
      wheres.add('a.appointment_date >= ?');
      args.add(startDate);
    }
    if (endDate != null) {
      wheres.add('a.appointment_date < ?');
      args.add(endDate);
    }
    if (customerId != null) {
      wheres.add('a.customer_id = ?');
      args.add(customerId);
    }
    if (bookingId != null) {
      wheres.add('a.booking_id = ?');
      args.add(bookingId);
    }
    if (status != null) {
      wheres.add('a.status = ?');
      args.add(status.dbValue);
    }

    final where = wheres.isEmpty ? '' : 'WHERE ${wheres.join(' AND ')}';
    final rows = await db.rawQuery('''
      SELECT a.*, c.name AS customer_name, c.phone AS customer_phone,
        ${PrepaidDao.advanceFor('a')}
      FROM appointments a
      JOIN customers c ON c.id = a.customer_id
      $where
      ORDER BY a.appointment_date ASC, a.start_time ASC, a.id ASC
    ''', args);
    final appointments = rows.map((r) => Appointment.fromMap(r)).toList();
    await _attachServices(db, appointments);
    return appointments;
  }

  Future<Appointment?> get(int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT a.*, c.name AS customer_name, c.phone AS customer_phone,
        ${PrepaidDao.advanceFor('a')}
      FROM appointments a
      JOIN customers c ON c.id = a.customer_id
      WHERE a.id = ?
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) return null;
    final appointment = Appointment.fromMap(rows.first);
    await _attachServices(db, [appointment]);
    return appointment;
  }

  Future<void> _attachServices(
      DatabaseExecutor db, List<Appointment> appointments) async {
    if (appointments.isEmpty) return;
    final ids = appointments.map((a) => a.id).whereType<int>().toList();
    if (ids.isEmpty) return;
    final placeholders = List.filled(ids.length, '?').join(',');
    final rows = await db.rawQuery(
      '''
      SELECT s.*, t.name AS staff_name
      FROM appointment_services s LEFT JOIN staff t ON t.id = s.staff_id
      WHERE s.appointment_id IN ($placeholders) ORDER BY s.id ASC
      ''',
      ids,
    );
    final byAppointment = <int, List<AppointmentService>>{};
    for (final row in rows) {
      final service = AppointmentService.fromMap(row);
      byAppointment.putIfAbsent(service.appointmentId, () => []).add(service);
    }
    for (final appointment in appointments) {
      appointment.services = byAppointment[appointment.id] ?? const [];
    }
  }

  Future<List<AppointmentService>> getServices(int appointmentId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'appointment_services',
      where: 'appointment_id = ?',
      whereArgs: [appointmentId],
      orderBy: 'id ASC',
    );
    return rows.map((r) => AppointmentService.fromMap(r)).toList();
  }

  Future<int> insert(Appointment appointment,
          {List<AppointmentService> services = const []}) async =>
      (await insertAll([appointment], services: services)).single;

  /// Adds [appointments], each with [services]. All are saved or none. Several
  /// become a series.
  Future<List<int>> insertAll(List<Appointment> appointments,
      {List<AppointmentService> services = const []}) async {
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      final ids = <int>[];
      for (final appointment in appointments) {
        await _checkBooking(txn, appointment);
        final id = await txn.insert('appointments', appointment.toMap());
        ids.add(id);
        await _insertServices(txn, id, services);
      }
      if (ids.length > 1) {
        await txn.update('appointments', {'series_id': ids.first},
            where: 'id IN (${ids.join(',')})');
      }
      return ids;
    });
  }

  /// The money of a booking is its customer's, so its events are too.
  Future<void> _checkBooking(DatabaseExecutor db, Appointment appointment) async {
    if (appointment.bookingId == null) return;
    final same = await db.query('bookings',
        columns: ['id'],
        where: 'id = ? AND customer_id = ?',
        whereArgs: [appointment.bookingId, appointment.customerId]);
    if (same.isEmpty) {
      throw BillException(tr('An event belongs to the customer of its booking.'));
    }
  }

  Future<void> _insertServices(
      DatabaseExecutor db, int appointmentId, List<AppointmentService> services) async {
    for (final service in services) {
      await db.insert(
          'appointment_services', service.copyWith(appointmentId: appointmentId).toMap());
    }
  }

  Future<void> update(Appointment appointment, {List<AppointmentService>? services}) =>
      updateAll([appointment], services: services);

  /// Saves [appointments], each with [services] when given. All are saved or
  /// none.
  Future<void> updateAll(List<Appointment> appointments,
      {List<AppointmentService>? services}) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      for (final appointment in appointments) {
        await _checkBooking(txn, appointment);
        final advance = await txn.query('prepaid',
            columns: ['id'],
            where: 'appointment_id = ? AND customer_id != ?',
            whereArgs: [appointment.id, appointment.customerId],
            limit: 1);
        if (advance.isNotEmpty) {
          throw BillException(tr('An advance was taken for this appointment, so it cannot be '
              'moved to another customer. Cancel it and book a new one.'));
        }
        await txn.update(
          'appointments',
          {...appointment.toMap(), 'updated_date': DateTime.now().toIso8601String()},
          where: 'id = ?',
          whereArgs: [appointment.id],
        );
        if (services == null) continue;
        await txn.delete('appointment_services',
            where: 'appointment_id = ?', whereArgs: [appointment.id]);
        await _insertServices(txn, appointment.id!, services);
      }
    });
  }

  /// The pending appointments of the same series on days after [appointment].
  Future<List<Appointment>> getLaterInSeries(Appointment appointment) async {
    if (appointment.seriesId == null) return const [];
    final later = await getAll(
      startDate: appointment.appointmentDate,
      customerId: appointment.customerId,
      status: AppointmentStatus.pending,
    );
    return later
        .where((a) =>
            a.seriesId == appointment.seriesId &&
            a.appointmentDate.compareTo(appointment.appointmentDate) > 0)
        .toList();
  }

  /// How many appointments each customer missed, for those who missed any.
  Future<Map<int, int>> getMissedCounts() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery(
        'SELECT customer_id, COUNT(*) AS missed FROM appointments WHERE status = ? GROUP BY customer_id',
        [AppointmentStatus.notAttended.dbValue]);
    return {for (final r in rows) r['customer_id'] as int: r['missed'] as int};
  }

  Future<void> cancelAll(List<int> ids) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'appointments',
      {
        'status': AppointmentStatus.cancelled.dbValue,
        'updated_date': DateTime.now().toIso8601String(),
      },
      where: 'id IN (${ids.join(',')})',
    );
  }

  Future<void> updateStatus(int id, AppointmentStatus status, {int? visitId}) async {
    final db = await AppDatabase.instance.database;
    final values = <String, dynamic>{
      'status': status.dbValue,
      'updated_date': DateTime.now().toIso8601String(),
    };
    if (visitId != null) {
      values['visit_id'] = visitId;
    }
    await db.update('appointments', values, where: 'id = ?', whereArgs: [id]);
  }

  /// Appointments still to be completed, from the start of today: one whose time
  /// has passed still needs a bill, or to be marked as not attended.
  Future<List<Appointment>> getUpcoming({int limit = 20}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT a.*, c.name AS customer_name, c.phone AS customer_phone,
        ${PrepaidDao.advanceFor('a')}
      FROM appointments a
      JOIN customers c ON c.id = a.customer_id
      WHERE a.status = ?
        AND a.appointment_date >= ?
      ORDER BY a.appointment_date ASC, a.start_time ASC, a.id ASC
      LIMIT $limit
    ''', [AppointmentStatus.pending.dbValue, _dateOnly(DateTime.now())]);
    final appointments = rows.map((r) => Appointment.fromMap(r)).toList();
    await _attachServices(db, appointments);
    return appointments;
  }

  Future<List<Appointment>> getForCustomer(int customerId) {
    return getAll(customerId: customerId);
  }

  Future<void> delete(int id) => deleteAll([id]);

  /// Deletes all of [ids], or none if any is linked to a visit.
  Future<void> deleteAll(List<int> ids) async {
    final db = await AppDatabase.instance.database;
    final list = ids.join(',');
    await db.transaction((txn) async {
      final linked = await txn.query('appointments',
          columns: ['id'], where: 'id IN ($list) AND visit_id IS NOT NULL', limit: 1);
      if (linked.isNotEmpty) {
        throw InUseException(
          tr('This appointment is already linked to a visit and cannot be deleted.'),
        );
      }
      final paid = await txn.query('prepaid',
          columns: ['id'], where: 'appointment_id IN ($list)', limit: 1);
      if (paid.isNotEmpty) {
        throw InUseException(
            tr('An advance was taken for this appointment, so it cannot be deleted. Cancel it instead.'));
      }
      await txn.delete('appointment_services', where: 'appointment_id IN ($list)');
      await txn.delete('appointments', where: 'id IN ($list)');
    });
  }

  /// Pending appointments that share some time with any of [appointments],
  /// leaving out the saved copies of those.
  Future<List<Appointment>> getOverlapping(List<Appointment> appointments) async {
    final ids = appointments.map((a) => a.id).toSet();
    final found = <int?, Appointment>{};
    for (final appointment in appointments) {
      final sameDay = await getAll(
        date: DateTime.parse(appointment.appointmentDate),
        status: AppointmentStatus.pending,
      );
      for (final a in sameDay) {
        if (!ids.contains(a.id) && a.overlaps(appointment)) found[a.id] = a;
      }
    }
    return found.values.toList();
  }

  String _dateOnly(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
