import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';
import '../../models/visit_models.dart';
import 'db_exceptions.dart';

/// SQL that leaves out cancelled visits. [visits] is the table's name or alias
/// in the query. Every query that counts or adds up visits needs it.
String notCancelled(String visits) => "$visits.payment_status != 'CANCELLED'";

/// What a bill is worth and what has been paid, read from stored data. Used
/// inside a transaction, so a change never relies on figures from a screen
/// that may be out of date.
class BillState {
  /// Totals can carry tiny rounding errors, so smaller balances count as zero.
  static const tolerance = 0.005;

  final double finalTotal;

  /// An older version could lower total_paid below the recorded payments, or
  /// save a payment without updating the bill, and imported bills may have a
  /// paid total without payment rows. The larger figure is used in every case.
  final double paid;
  final bool isWrittenOff;

  const BillState._(this.finalTotal, this.paid, this.isWrittenOff);

  double get pending => pendingFor(finalTotal);

  /// What would be owed if the bill's total were [total].
  double pendingFor(double total) =>
      total - paid > tolerance ? total - paid : 0.0;

  /// Throws [BillException] if the bill was cancelled, so nothing on a
  /// cancelled bill can be changed.
  static Future<BillState> read(DatabaseExecutor db, int visitId) async {
    final rows = await db.rawQuery('''
      SELECT v.final_total, v.total_paid, v.payment_status,
        (SELECT COALESCE(SUM(p.amount), 0) FROM payments p
          WHERE p.visit_id = v.id AND p.cancelled_date IS NULL) AS payments_total,
        EXISTS (SELECT 1 FROM write_offs w
          WHERE w.visit_id = v.id AND w.reversed_date IS NULL) AS written_off
      FROM visits v
      WHERE v.id = ?
    ''', [visitId]);
    if (rows.isEmpty) throw BillException(tr('This bill no longer exists.'));
    final row = rows.first;
    if (row['payment_status'] == PaymentStatus.cancelled.dbValue) {
      throw BillException(tr('This bill was cancelled, so it cannot be changed.'));
    }
    return BillState._(
      (row['final_total'] as num).toDouble(),
      math.max((row['total_paid'] as num? ?? 0).toDouble(),
          (row['payments_total'] as num).toDouble()),
      row['written_off'] == 1 ||
          row['payment_status'] == PaymentStatus.writtenOff.dbValue,
    );
  }

  /// Saves the paid amount, balance and status of a bill.
  static Future<void> save(
    DatabaseExecutor db,
    int visitId, {
    required double paid,
    required double pending,
    PaymentStatus? status,
  }) async {
    await db.update(
      'visits',
      {
        'total_paid': paid,
        'pending_amount': pending,
        'payment_status':
            (status ?? PaymentStatusX.fromAmounts(paid, pending)).dbValue,
        'updated_date': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [visitId],
    );
  }
}
