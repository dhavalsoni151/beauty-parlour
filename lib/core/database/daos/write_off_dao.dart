import '../../l10n/l10n.dart';
import '../app_database.dart';
import '../../models/visit_models.dart';
import 'bill_state.dart';
import 'db_exceptions.dart';

class WriteOffDao {
  /// Writes off everything still owed on a bill. The write-off and the bill's
  /// new balance are saved together or not at all. The paid amount is not
  /// changed, because a write-off is never money collected.
  Future<void> writeOff(int visitId, String reason) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      final bill = await BillState.read(txn, visitId);
      if (bill.isWrittenOff) {
        throw BillException(tr('This balance has already been written off.'));
      }
      if (bill.pending == 0) {
        throw BillException(tr('Nothing is owed on this bill.'));
      }
      final now = DateTime.now().toIso8601String();
      await txn.insert('write_offs', {
        ...WriteOff(
          visitId: visitId,
          amount: bill.pending,
          writeOffDate: now,
          reason: reason,
        ).toMap(),
        'created_date': now,
      });
      await BillState.save(txn, visitId,
          paid: bill.paid, pending: 0, status: PaymentStatus.writtenOff);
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
      final bill = await BillState.read(txn, visitId);
      if (!bill.isWrittenOff) {
        throw BillException(tr('This bill has no write-off to reverse.'));
      }
      await txn.update(
          'write_offs', {'reversed_date': DateTime.now().toIso8601String()},
          where: 'visit_id = ? AND reversed_date IS NULL', whereArgs: [visitId]);
      await BillState.save(txn, visitId, paid: bill.paid, pending: bill.pending);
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
