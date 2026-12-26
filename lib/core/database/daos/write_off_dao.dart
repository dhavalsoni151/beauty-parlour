import '../app_database.dart';
import '../../models/visit_models.dart';
import 'db_exceptions.dart';

class WriteOffDao {
  Future<int> insert(WriteOff writeOff) async {
    final db = await AppDatabase.instance.database;
    return db.insert('write_offs', {
      ...writeOff.toMap(),
      'created_date': DateTime.now().toIso8601String(),
    });
  }

  /// Puts a written-off balance back on the bill. The write-off is marked as
  /// reversed, not deleted. Both changes are saved together or not at all.
  ///
  /// The balance is worked out from the bill itself, which also corrects bills
  /// that an older version of the app left both pending and written off.
  Future<void> reverseForVisit(int visitId) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      final rows = await txn.query('visits',
          columns: ['final_total', 'total_paid', 'payment_status'],
          where: 'id = ?',
          whereArgs: [visitId]);
      if (rows.isEmpty) throw const BillException('This bill no longer exists.');
      final now = DateTime.now().toIso8601String();
      final reversed = await txn.update('write_offs', {'reversed_date': now},
          where: 'visit_id = ? AND reversed_date IS NULL', whereArgs: [visitId]);
      if (reversed == 0 &&
          rows.first['payment_status'] != PaymentStatus.writtenOff.dbValue) {
        throw const BillException('This bill has no write-off to reverse.');
      }

      final totalPaid = (rows.first['total_paid'] as num? ?? 0).toDouble();
      final finalTotal = (rows.first['final_total'] as num).toDouble();
      final pending = (finalTotal - totalPaid).clamp(0.0, double.infinity);
      await txn.update(
        'visits',
        {
          'pending_amount': pending,
          'payment_status':
              PaymentStatusX.fromAmounts(totalPaid, pending).dbValue,
          'updated_date': now,
        },
        where: 'id = ?',
        whereArgs: [visitId],
      );
    });
  }

  /// All write-offs for a visit, including reversed ones.
  Future<List<WriteOff>> getForVisit(int visitId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('write_offs',
        where: 'visit_id = ?', whereArgs: [visitId]);
    return rows.map((r) => WriteOff.fromMap(r)).toList();
  }
}
