import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';
import '../app_database.dart';
import '../../models/appointment_models.dart';
import '../../models/gst.dart';
import '../../models/visit_models.dart';
import '../../utils/formatters.dart';
import 'bill_state.dart';
import 'settings_dao.dart';
import 'coupon_dao.dart';
import 'db_exceptions.dart';
import 'gst_dao.dart';
import 'prepaid_dao.dart';
import 'product_dao.dart';
import 'reward_dao.dart';
import 'staff_dao.dart';

/// Money received above the total of a bill.
typedef BillExtra = ({double amount, PaymentMethod method});

class VisitDao {
  /// Saves a full visit (visit + visit_services + payments, and the products in
  /// [visit]) atomically.
  /// The whole thing rolls back if any insert fails.
  ///
  /// With [appointmentId], that appointment is completed and linked to the visit
  /// in the same step. Throws [BillException] and saves nothing if it is no
  /// longer pending, so one appointment can't produce two visits.
  ///
  /// [extra] is what the customer paid above the total, kept as their credit.
  Future<int> insertVisit(
    Visit visit,
    List<VisitService> services,
    List<Payment> payments, {
    int? appointmentId,
    BillExtra? extra,
  }) async {
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      await CouponDao.verify(txn, visit, sessions: await PrepaidDao.sessionsIn(txn, payments));
      final createdAt = DateTime.now().toIso8601String();
      final gst = await GstDao.forNew(txn, visit);
      final visitId = await txn.insert('visits', {
        ...visit.toMap(),
        ...await RewardDao.settle(txn, visit),
        ...?gst?.columns,
      });
      await _insertServices(txn, visitId, services, gst?.settings);
      await ProductDao.saveOnBill(txn, visitId, visit.products, gst?.settings);
      for (final p in payments) {
        final map = p.toMap()
          ..['visit_id'] = visitId
          ..['created_date'] = createdAt;
        await txn.insert('payments', map);
      }
      for (final p in payments) {
        if (p.prepaidId case final id?) {
          await PrepaidDao.verifyUse(txn, id, visit.customerId,
              amount: p.amount, date: visit.visitDate);
        }
      }
      await PrepaidDao.verifySessionLines(txn, visitId);
      if (extra != null) {
        await PrepaidDao.addCreditIn(txn, visit.customerId, extra.amount, extra.method,
            visitId: visitId, note: tr('Extra from bill #{visitId}', {'visitId': visitId}));
      }
      // This was that bill, or replaced it. Together with saving it, so that a
      // bill can't be continued and saved a second time.
      await txn.delete('settings', where: 'key = ?', whereArgs: [SettingsDao.unfinishedBill]);
      if (appointmentId != null) {
        final completed = await txn.update(
          'appointments',
          {
            'status': AppointmentStatus.completed.dbValue,
            'visit_id': visitId,
            'updated_date': createdAt,
          },
          where: 'id = ? AND status = ?',
          whereArgs: [appointmentId, AppointmentStatus.pending.dbValue],
        );
        if (completed == 0) {
          throw BillException(tr('This appointment is no longer pending, '
              'so the visit was not saved.'));
        }
        await PrepaidDao.settleAdvanceOnBill(txn, appointmentId, visitId);
      }
      return visitId;
    });
  }

  static Future<void> _insertServices(
      DatabaseExecutor db, int visitId, List<VisitService> services, GstSettings? gst) async {
    final now = DateTime.now().toIso8601String();
    for (final s in services) {
      await db.insert('visit_services', {
        ...s.toMap(),
        'visit_id': visitId,
        'created_at': s.createdAt ?? now,
        if (s.staffId case final id? when s.commission == null)
          'commission': await StaffDao.commissionOf(db, id),
        if (s.productCost == null)
          'product_cost': await ProductDao.costOfService(db, s.serviceId),
        'gst_rate': gst == null ? null : s.gstRate ?? gst.serviceRate,
      });
    }
  }

  /// The customer's most recent visit that wasn't cancelled, with its services.
  Future<Visit?> getLastVisit(int customerId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT v.id FROM visits v
      WHERE v.customer_id = ? AND ${notCancelled('v')}
      ORDER BY v.visit_date DESC, v.id DESC LIMIT 1
    ''', [customerId]);
    return rows.isEmpty ? null : get(rows.first['id'] as int);
  }

  /// The names of the services and products on each of the customer's bills, by bill.
  Future<Map<int, List<String>>> getServiceNames(int customerId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT vs.visit_id, vs.service_name_snapshot AS name, 0 AS part, vs.id
      FROM visit_services vs JOIN visits v ON v.id = vs.visit_id WHERE v.customer_id = ?1
      UNION ALL
      SELECT vp.visit_id, vp.product_name_snapshot, 1, vp.id
      FROM visit_products vp JOIN visits v ON v.id = vp.visit_id WHERE v.customer_id = ?1
      ORDER BY 3, 4
    ''', [customerId]);
    final names = <int, List<String>>{};
    for (final r in rows) {
      (names[r['visit_id'] as int] ??= []).add(r['name'] as String);
    }
    return names;
  }

  /// The customers with the latest visits, latest first.
  Future<List<int>> getRecentCustomerIds({int limit = 5}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT v.customer_id FROM visits v
      JOIN customers c ON c.id = v.customer_id AND c.is_active = 1
      WHERE ${notCancelled('v')}
      GROUP BY v.customer_id
      ORDER BY MAX(v.visit_date) DESC, MAX(v.id) DESC
      LIMIT ?
    ''', [limit]);
    return [for (final r in rows) r['customer_id'] as int];
  }

  /// Updates an existing visit's details and replaces its service lines and
  /// products.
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
      final bill = await BillState.read(txn, visit.id!);
      if (bill.isWrittenOff) throw BillException(writtenOffMessage);
      final payments = await txn.query('payments', where: 'visit_id = ?', whereArgs: [visit.id]);
      await CouponDao.verify(txn, visit,
          sessions: await PrepaidDao.sessionsIn(txn, payments.map(Payment.fromMap).toList()));
      final others = await txn.rawQuery('''
        SELECT 1 FROM visits v WHERE v.id = ?1 AND v.customer_id != ?2 AND (
          EXISTS (SELECT 1 FROM payments p WHERE p.visit_id = v.id
            AND p.prepaid_id IS NOT NULL AND p.cancelled_date IS NULL)
          OR EXISTS (SELECT 1 FROM prepaid_entries e WHERE e.visit_id = v.id
            AND e.cancelled_date IS NULL))
      ''', [visit.id, visit.customerId]);
      if (others.isNotEmpty) {
        throw BillException(tr('This bill used or added credit of its customer, so it '
            'cannot be moved to someone else. Cancel it and make a new one.'));
      }
      final paid = bill.paid;
      if (visit.finalTotal < paid - BillState.tolerance) {
        throw BillException(
            tr('{paid} has already been paid on this '
            'bill, so its total cannot be less than that.', {'paid': AppFormatters.formatCurrency(paid)}));
      }
      final pending = bill.pendingFor(visit.finalTotal);
      await txn.update(
        'visits',
        {
          ...visit.toMap(),
          ...await RewardDao.settle(txn, visit),
          'total_paid': paid,
          'pending_amount': pending,
          'payment_status': PaymentStatusX.fromAmounts(paid, pending).dbValue,
          'updated_date': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [visit.id],
      );
      await txn.delete('visit_services', where: 'visit_id = ?', whereArgs: [visit.id]);
      final gst = await GstDao.forSaved(txn, visit.id!);
      await _insertServices(txn, visit.id!, services, gst);
      await ProductDao.saveOnBill(txn, visit.id!, visit.products, gst);
      await PrepaidDao.verifySessionLines(txn, visit.id!);
    });
  }

  /// Cancels a visit that was entered by mistake. The visit, its payments and
  /// its write-offs are kept as a record but no longer count anywhere.
  ///
  /// The appointment it came from, if any, is pending again so it can be billed
  /// correctly. Returns that appointment's id.
  ///
  /// Prepaid money that paid it can be used again. Credit it added is taken
  /// back; if that was already used, this throws and nothing changes.
  Future<int?> cancelVisit(int visitId, String reason) async {
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      final bill = await BillState.read(txn, visitId);
      await BillState.save(txn, visitId,
          paid: bill.paid, pending: 0, status: PaymentStatus.cancelled);
      await ProductDao.matchStock(txn, visitId);
      await PrepaidDao.cancelFromVisit(txn, visitId, reason);
      final now = DateTime.now().toIso8601String();
      await txn.update('visits', {'cancelled_date': now, 'cancel_reason': reason},
          where: 'id = ?', whereArgs: [visitId]);
      final appointments = await txn.query('appointments',
          columns: ['id'], where: 'visit_id = ?', whereArgs: [visitId]);
      if (appointments.isEmpty) return null;
      await txn.update(
        'appointments',
        {
          'status': AppointmentStatus.pending.dbValue,
          'visit_id': null,
          'updated_date': now,
        },
        where: 'visit_id = ?',
        whereArgs: [visitId],
      );
      return appointments.first['id'] as int;
    });
  }

  static String get writtenOffMessage =>
      tr('This balance was written off. Reverse the write-off before editing the bill.');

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
    visit.products = await ProductDao.getOnBill(db, id);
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

  /// The [count] latest visits that weren't cancelled, newest first, with their
  /// services.
  Future<List<Visit>> getRecentVisits(int count) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT v.*, c.name AS customer_name, c.phone AS customer_phone
      FROM visits v
      JOIN customers c ON c.id = v.customer_id
      WHERE ${notCancelled('v')}
      ORDER BY v.visit_date DESC, v.id DESC
      LIMIT ?
    ''', [count]);
    final visits = rows.map(Visit.fromMap).toList();
    for (final visit in visits) {
      visit.services = await getVisitServices(visit.id!);
    }
    return visits;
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

  /// How many bills [getPendingVisits] returns, and what is still owed on them.
  Future<(int, double)> getPendingTotal() async {
    final db = await AppDatabase.instance.database;
    final row = (await db.rawQuery('''
      SELECT COUNT(*) AS bills, COALESCE(SUM(pending_amount), 0) AS total
      FROM visits
      WHERE payment_status IN ('PENDING', 'PARTIALLY_PAID')
    ''')).first;
    return ((row['bills'] as num).toInt(), (row['total'] as num).toDouble());
  }

  Future<List<VisitService>> getVisitServices(int visitId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT s.*, t.name AS staff_name
      FROM visit_services s LEFT JOIN staff t ON t.id = s.staff_id
      WHERE s.visit_id = ? ORDER BY s.id
    ''', [visitId]);
    return rows.map((r) => VisitService.fromMap(r)).toList();
  }

  Future<List<Payment>> getPaymentsForVisit(int visitId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT p.*, x.kind AS prepaid_kind, x.service_id AS prepaid_service_id
      FROM payments p LEFT JOIN prepaid x ON x.id = p.prepaid_id
      WHERE p.visit_id = ? ORDER BY p.payment_date, p.id
    ''', [visitId]);
    return rows.map((r) => Payment.fromMap(r)).toList();
  }
}
