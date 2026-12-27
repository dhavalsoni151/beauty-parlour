import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';
import '../../models/coupon.dart';
import '../../models/visit_models.dart';
import '../../utils/bill_math.dart';
import '../app_database.dart';
import 'bill_state.dart';
import 'db_exceptions.dart';

class CouponDao {
  static final _select = '''
    SELECT c.*, (SELECT COUNT(*) FROM visits v
      WHERE v.coupon_id = c.id AND ${notCancelled('v')}) AS used
    FROM coupons c''';

  /// Every coupon, the last to expire first.
  Future<List<Coupon>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('$_select ORDER BY c.expiry_date DESC, c.id DESC');
    return rows.map(Coupon.fromMap).toList();
  }

  Future<Coupon?> findByCode(String code) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('$_select WHERE c.code = ?', [Coupon.normalise(code)]);
    return rows.isEmpty ? null : Coupon.fromMap(rows.first);
  }

  /// Adds [coupon], or replaces the saved one with the same id. Bills that used
  /// it keep the discount they had.
  Future<void> save(Coupon coupon) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      final same = await txn.query('coupons',
          columns: ['id'], where: 'code = ? AND id != ?', whereArgs: [coupon.code, coupon.id ?? -1]);
      if (same.isNotEmpty) {
        throw DuplicateException(tr('There is already a coupon with the code {code}.',
            {'code': coupon.code}));
      }
      if (coupon.id == null) {
        await txn.insert('coupons', coupon.toMap());
      } else {
        await txn.update('coupons', coupon.toMap(), where: 'id = ?', whereArgs: [coupon.id]);
      }
    });
  }

  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      if (await isLinked(txn, 'coupon_id', id, ['visits'])) {
        throw InUseException(
            tr('This coupon has been used on a bill, so it cannot be deleted. Deactivate it instead.'));
      }
      await txn.delete('coupons', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Checks the coupon on [visit] as the bill is saved, inside the same
  /// transaction. Throws [BillException] if it can't be used.
  ///
  /// A bill that already has the coupon keeps it after it expires or is used
  /// up; only the minimum bill still applies. It applies to what isn't paid with
  /// package [sessions].
  static Future<void> verify(DatabaseExecutor db, Visit visit, {double sessions = 0}) async {
    if (visit.couponId == null) return;
    final subtotal = visit.subtotal - sessions;
    final rows = await db.rawQuery('$_select WHERE c.id = ?', [visit.couponId]);
    if (rows.isEmpty) {
      throw BillException(tr('Coupon {couponCode} no longer exists. Please remove it.',
          {'couponCode': visit.couponCode}));
    }
    final coupon = Coupon.fromMap(rows.first);
    final kept = visit.id != null &&
        (await db.query('visits',
                columns: ['id'],
                where: 'id = ? AND coupon_id = ?',
                whereArgs: [visit.id, visit.couponId]))
            .isNotEmpty;
    final problem = kept
        ? coupon.minBillProblem(subtotal)
        : coupon.problemFor(date: visit.visitDate, subtotal: subtotal);
    if (problem != null) throw BillException(problem);
    if (!kept &&
        (visit.discountType != coupon.type ||
            visit.discountValue != limitDiscountValue(coupon.type, coupon.value, subtotal))) {
      throw BillException(tr('Coupon {code} was changed. Please remove it and apply it again.',
          {'code': coupon.code}));
    }
  }
}
