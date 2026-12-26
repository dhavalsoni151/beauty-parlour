import '../app_database.dart';
import '../../models/visit_models.dart';
import '../../utils/bill_math.dart';
import '../../utils/formatters.dart';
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

  /// Cancels a payment recorded by mistake. It is kept as a record, and its
  /// amount is owed on the bill again.
  Future<void> cancel(int paymentId, String reason) =>
      _replace(paymentId, reason, null);

  /// Replaces a payment that has the wrong amount or method. The old one is
  /// kept as cancelled, and the new one keeps its date, so the money still
  /// counts on the day it was paid.
  Future<void> correct(
          int paymentId, String reason, double amount, PaymentMethod method) =>
      _replace(paymentId, reason, (amount, method));

  Future<void> _replace(
      int paymentId, String reason, (double, PaymentMethod)? correction) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      final rows = await txn.query('payments',
          where: 'id = ? AND cancelled_date IS NULL', whereArgs: [paymentId]);
      if (rows.isEmpty) {
        throw const BillException('This payment was already cancelled.');
      }
      final old = Payment.fromMap(rows.first);
      final bill = await BillState.read(txn, old.visitId);
      if (bill.isWrittenOff) {
        throw const BillException('The rest of this bill was written off. '
            'Reverse the write-off before changing a payment.');
      }

      final now = DateTime.now().toIso8601String();
      await txn.update('payments', {'cancelled_date': now, 'cancel_reason': reason},
          where: 'id = ?', whereArgs: [paymentId]);
      var paid = bill.paid - old.amount;
      if (paid < BillState.tolerance) paid = 0;
      var pending = bill.finalTotal - paid > BillState.tolerance
          ? bill.finalTotal - paid
          : 0.0;

      if (correction != null) {
        final (entered, method) = correction;
        if (!entered.isFinite || entered <= 0) {
          throw const BillException('Enter an amount above ₹0.');
        }
        if (pending == 0) {
          throw const BillException('The other payments already cover this bill. '
              'Cancel this payment instead.');
        }
        if (entered > amountToClear(pending)) {
          throw BillException('The most this payment can be is '
              '${AppFormatters.formatCurrency(amountToClear(pending))}, '
              'or the bill would be overpaid.');
        }
        final result = applyPayment(entered, pending);
        await txn.insert('payments', {
          ...Payment(
            visitId: old.visitId,
            paymentDate: old.paymentDate,
            amount: result.amount,
            paymentMethod: method,
            notes: old.notes,
          ).toMap(),
          'created_date': now,
        });
        paid += result.amount;
        pending = result.pending;
      }
      await BillState.save(txn, old.visitId, paid: paid, pending: pending);
    });
  }

  Future<List<Payment>> getForVisit(int visitId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('payments',
        where: 'visit_id = ?', whereArgs: [visitId], orderBy: 'payment_date ASC');
    return rows.map((r) => Payment.fromMap(r)).toList();
  }
}
