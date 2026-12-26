import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import '../app_database.dart';
import '../../models/visit_models.dart';
import '../../utils/formatters.dart';
import 'db_exceptions.dart';

class VisitDao {
  /// Saves a full visit (visit + visit_services + payments) atomically.
  /// The whole thing rolls back if any insert fails.
  Future<int> insertVisit(
    Visit visit,
    List<VisitService> services,
    List<Payment> payments,
  ) async {
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      final createdAt = DateTime.now().toIso8601String();
      final visitId = await txn.insert('visits', visit.toMap());
      for (final s in services) {
        final map = s.toMap()
          ..['visit_id'] = visitId
          ..['created_at'] = s.createdAt ?? createdAt;
        await txn.insert('visit_services', map);
      }
      for (final p in payments) {
        final map = p.toMap()
          ..['visit_id'] = visitId
          ..['created_date'] = createdAt;
        await txn.insert('payments', map);
      }
      return visitId;
    });
  }

  /// Updates an existing visit's details and replaces its service lines.
  /// Since it writes to the same `visits`/`visit_services` rows the reports
  /// and dashboard read from, every aggregate automatically reflects the edit.
  ///
  /// Throws [BillException] and changes nothing if the balance was written off,
  /// or if the new total is below what the customer has already paid. The paid
  /// amount, balance and status are worked out here from the stored payments,
  /// not taken from [visit].
  Future<void> updateVisit(Visit visit, List<VisitService> services) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      final paid = await _paidOnEditableBill(txn, visit.id!);
      // Totals can carry tiny rounding errors from percentage discounts.
      const tolerance = 0.005;
      if (visit.finalTotal < paid - tolerance) {
        throw BillException(
            '${AppFormatters.formatCurrency(paid)} has already been paid on this '
            'bill, so its total cannot be less than that.');
      }
      final balance = visit.finalTotal - paid;
      final pending = balance > tolerance ? balance : 0.0;
      await txn.update(
        'visits',
        {
          ...visit.toMap(),
          'total_paid': paid,
          'pending_amount': pending,
          'payment_status': PaymentStatusX.fromAmounts(paid, pending).dbValue,
          'updated_date': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [visit.id],
      );
      await txn.delete('visit_services', where: 'visit_id = ?', whereArgs: [visit.id]);
      final createdAt = DateTime.now().toIso8601String();
      for (final s in services) {
        final map = s.toMap()
          ..['visit_id'] = visit.id
          ..['created_at'] = s.createdAt ?? createdAt;
        await txn.insert('visit_services', map);
      }
    });
  }

  /// The amount already paid on a bill, or a [BillException] if the bill can't
  /// be edited.
  Future<double> _paidOnEditableBill(DatabaseExecutor db, int visitId) async {
    final rows = await db.rawQuery('''
      SELECT v.total_paid, v.payment_status,
        (SELECT COALESCE(SUM(p.amount), 0) FROM payments p
          WHERE p.visit_id = v.id) AS payments_total,
        EXISTS (SELECT 1 FROM write_offs w
          WHERE w.visit_id = v.id AND w.reversed_date IS NULL) AS written_off
      FROM visits v
      WHERE v.id = ?
    ''', [visitId]);
    if (rows.isEmpty) throw const BillException('This bill no longer exists.');
    final row = rows.first;
    if (row['written_off'] == 1 ||
        row['payment_status'] == PaymentStatus.writtenOff.dbValue) {
      throw const BillException(writtenOffMessage);
    }
    // An older version could lower total_paid below the recorded payments, and
    // imported bills may have a paid total without payment rows. The larger
    // figure is the correct one in both cases.
    return math.max((row['total_paid'] as num? ?? 0).toDouble(),
        (row['payments_total'] as num).toDouble());
  }

  static const writtenOffMessage =
      'This balance was written off. Reverse the write-off before editing the bill.';

  Future<Visit?> get(int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT v.*, c.name AS customer_name, c.phone AS customer_phone
      FROM visits v
      JOIN customers c ON c.id = v.customer_id
      WHERE v.id = ?
    ''', [id]);
    if (rows.isEmpty) return null;
    final visit = Visit.fromMap(rows.first);
    visit.services = await getVisitServices(id);
    visit.payments = await getPaymentsForVisit(id);
    return visit;
  }

  Future<List<Visit>> getVisits({
    int? customerId,
    String? startDate,
    String? endDate,
    String? paymentStatus,
  }) async {
    final db = await AppDatabase.instance.database;
    final wheres = <String>[];
    final args = <dynamic>[];
    if (customerId != null) {
      wheres.add('v.customer_id = ?');
      args.add(customerId);
    }
    if (startDate != null) {
      wheres.add('v.visit_date >= ?');
      args.add(startDate);
    }
    if (endDate != null) {
      wheres.add('v.visit_date < ?');
      args.add(endDate);
    }
    if (paymentStatus != null) {
      wheres.add('v.payment_status = ?');
      args.add(paymentStatus);
    }
    final where = wheres.isEmpty ? '' : 'WHERE ${wheres.join(' AND ')}';
    final rows = await db.rawQuery('''
      SELECT v.*, c.name AS customer_name, c.phone AS customer_phone
      FROM visits v
      JOIN customers c ON c.id = v.customer_id
      $where
      ORDER BY v.visit_date DESC, v.id DESC
    ''', args);
    return rows.map((r) => Visit.fromMap(r)).toList();
  }

  Future<List<Visit>> getPendingVisits() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT v.*, c.name AS customer_name, c.phone AS customer_phone
      FROM visits v
      JOIN customers c ON c.id = v.customer_id
      WHERE v.payment_status IN ('PENDING', 'PARTIALLY_PAID')
      ORDER BY v.visit_date DESC
    ''');
    return rows.map((r) => Visit.fromMap(r)).toList();
  }

  Future<List<VisitService>> getVisitServices(int visitId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('visit_services',
        where: 'visit_id = ?', whereArgs: [visitId], orderBy: 'id ASC');
    return rows.map((r) => VisitService.fromMap(r)).toList();
  }

  Future<List<Payment>> getPaymentsForVisit(int visitId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('payments',
        where: 'visit_id = ?', whereArgs: [visitId], orderBy: 'payment_date ASC');
    return rows.map((r) => Payment.fromMap(r)).toList();
  }

  Future<void> updateVisitPayment(
    int visitId,
    double totalPaid,
    double pendingAmount,
    String paymentStatus,
  ) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'visits',
      {
        'total_paid': totalPaid,
        'pending_amount': pendingAmount,
        'payment_status': paymentStatus,
        'updated_date': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [visitId],
    );
  }
}
