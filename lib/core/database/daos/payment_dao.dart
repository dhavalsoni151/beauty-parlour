import '../../l10n/l10n.dart';
import '../app_database.dart';
import '../../models/visit_models.dart';
import '../../utils/bill_math.dart';
import '../../utils/formatters.dart';
import 'bill_state.dart';
import 'db_exceptions.dart';
import 'prepaid_dao.dart';
import 'visit_dao.dart';

class PaymentDao {
  /// Records a payment and updates the bill's balance, together or not at all.
  ///
  /// Returns the amount recorded, which is never more than the balance. It is 0
  /// when nothing was owed; the bill is then marked as paid if it wasn't.
  ///
  /// With [prepaidId] it is paid from that prepaid money, up to what is left of
  /// it. With [keepExtra], anything above the balance becomes customer credit.
  Future<double> receive(int visitId, double entered, PaymentMethod method,
      {int? prepaidId, bool keepExtra = false}) async {
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      final bill = await BillState.read(txn, visitId);
      if (bill.isWrittenOff) {
        throw BillException(tr('This balance was written off. '
            'Reverse the write-off before receiving a payment.'));
      }
      if (bill.pending == 0) {
        await BillState.save(txn, visitId, paid: bill.paid, pending: 0);
        return 0.0;
      }
      if (!entered.isFinite || entered <= 0) {
        throw BillException(tr('Enter an amount above ₹0.'));
      }
      final customerId = (await txn.query('visits',
          columns: ['customer_id'], where: 'id = ?', whereArgs: [visitId]))
          .single['customer_id'] as int;
      final result = applyPayment(entered, bill.pending);
      final now = DateTime.now().toIso8601String();
      await txn.insert('payments', {
        ...Payment(
          visitId: visitId,
          paymentDate: now,
          amount: result.amount,
          paymentMethod: prepaidId == null ? method : PaymentMethod.prepaid,
          prepaidId: prepaidId,
        ).toMap(),
        'created_date': now,
      });
      if (prepaidId != null) {
        await PrepaidDao.verifyUse(txn, prepaidId, customerId, amount: result.amount, date: now);
        await PrepaidDao.verifySessionLines(txn, visitId);
      }
      final extra = entered - amountToClear(bill.pending);
      if (keepExtra && prepaidId == null && extra > 0) {
        await PrepaidDao.addCreditIn(txn, customerId, extra, method,
            visitId: visitId, note: tr('Extra from bill #{visitId}', {'visitId': visitId}));
      }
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
        throw BillException(tr('This payment was already cancelled.'));
      }
      final old = Payment.fromMap(rows.first);
      if (old.isPrepaid && correction != null) {
        throw BillException(tr('This was paid with money received earlier, so it can only '
            'be cancelled. The money then goes back to the customer.'));
      }
      final bill = await BillState.read(txn, old.visitId);
      if (bill.isWrittenOff) {
        throw BillException(tr('The rest of this bill was written off. '
            'Reverse the write-off before changing a payment.'));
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
          throw BillException(tr('Enter an amount above ₹0.'));
        }
        if (pending == 0) {
          throw BillException(tr('The other payments already cover this bill. '
              'Cancel this payment instead.'));
        }
        if (entered > amountToClear(pending)) {
          throw BillException(tr('The most this payment can be is '
              '{amountToClear}, '
              'or the bill would be overpaid.', {'amountToClear': AppFormatters.formatCurrency(amountToClear(pending))}));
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

  Future<List<Payment>> getForVisit(int visitId) => VisitDao().getPaymentsForVisit(visitId);
}
