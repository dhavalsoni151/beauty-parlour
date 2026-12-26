import '../app_database.dart';
import '../../models/visit_models.dart';
import '../../utils/bill_math.dart';
import 'bill_state.dart';
import 'db_exceptions.dart';

class PaymentDao {
  /// Records a payment and updates the bill's balance, together or not at all.
  ///
  /// Returns the amount recorded, which is never more than the balance. It is 0
  /// when nothing was owed; the bill is then marked as paid if it wasn't.
  Future<double> receive(
      int visitId, double entered, PaymentMethod method) async {
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      final bill = await BillState.read(txn, visitId);
      if (bill.isWrittenOff) {
        throw const BillException('This balance was written off. '
            'Reverse the write-off before receiving a payment.');
      }
      if (bill.pending == 0) {
        await BillState.save(txn, visitId, paid: bill.paid, pending: 0);
        return 0.0;
      }
      if (!entered.isFinite || entered <= 0) {
        throw const BillException('Enter an amount above ₹0.');
      }
      final result = applyPayment(entered, bill.pending);
      final now = DateTime.now().toIso8601String();
      await txn.insert('payments', {
        ...Payment(
          visitId: visitId,
          paymentDate: now,
          amount: result.amount,
          paymentMethod: method,
        ).toMap(),
        'created_date': now,
      });
      await BillState.save(txn, visitId,
          paid: bill.paid + result.amount, pending: result.pending);
      return result.amount;
    });
  }

  Future<List<Payment>> getForVisit(int visitId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('payments',
        where: 'visit_id = ?', whereArgs: [visitId], orderBy: 'payment_date ASC');
    return rows.map((r) => Payment.fromMap(r)).toList();
  }
}
