import 'package:sqflite/sqflite.dart';

import '../../models/prepaid.dart';
import '../../models/visit_models.dart';
import '../../utils/formatters.dart';
import '../app_database.dart';
import 'bill_state.dart';
import 'db_exceptions.dart';

/// Money received before the service: when it was added, given back or used.
///
/// It counts as collected on the day it is received, and what is given back is
/// taken off that day's collected money. A bill paid with it has a payment with
/// a `prepaid_id`, which reports of collected money leave out. So cancelling
/// that bill or payment gives the money back to the customer by itself.
class PrepaidDao {
  /// What is left of the prepaid row [x], and how many bills it paid.
  static String _figures(String x) => '''
    (SELECT COALESCE(SUM(e.amount), 0) FROM prepaid_entries e
      WHERE e.prepaid_id = $x.id AND e.cancelled_date IS NULL)
    - (SELECT COALESCE(SUM(p.amount), 0) FROM payments p JOIN visits v ON v.id = p.visit_id
      WHERE p.prepaid_id = $x.id AND p.cancelled_date IS NULL AND ${notCancelled('v')}) AS balance,
    (SELECT COUNT(*) FROM payments p JOIN visits v ON v.id = p.visit_id
      WHERE p.prepaid_id = $x.id AND p.cancelled_date IS NULL AND ${notCancelled('v')}) AS uses
  ''';

  static Future<List<Prepaid>> _find(DatabaseExecutor db, String where, List<Object?> args) async {
    final rows = await db.rawQuery('''
      SELECT x.*, c.name AS customer_name, ${_figures('x')}
      FROM prepaid x LEFT JOIN customers c ON c.id = x.customer_id
      WHERE $where ORDER BY x.id
    ''', args);
    return [for (final r in rows) Prepaid.fromMap(r)];
  }

  static Future<Prepaid> _get(DatabaseExecutor db, int id) async {
    final found = await _find(db, 'x.id = ?', [id]);
    if (found.isEmpty) throw const BillException('This prepaid money no longer exists.');
    return found.single;
  }

  Future<Prepaid> get(int id) async => _get(await AppDatabase.instance.database, id);

  /// The customer's credit, or null when they never had any.
  Future<Prepaid?> getCredit(int customerId) async {
    final db = await AppDatabase.instance.database;
    return (await _find(db, "x.kind = 'CREDIT' AND x.customer_id = ?", [customerId])).firstOrNull;
  }

  /// Everything a bill of this customer can be paid with.
  Future<List<Prepaid>> getUsable(int customerId) async {
    final db = await AppDatabase.instance.database;
    final all = await _find(db, "x.kind = 'CREDIT' AND x.customer_id = ?", [customerId]);
    return [for (final p in all) if (p.balance > BillState.tolerance) p];
  }

  /// Everything that happened to it, latest first.
  Future<List<PrepaidLine>> getHistory(int id) async {
    final db = await AppDatabase.instance.database;
    final entries = await db.query('prepaid_entries', where: 'prepaid_id = ?', whereArgs: [id]);
    final uses = await db.rawQuery('''
      SELECT p.*, v.payment_status, v.cancel_reason AS bill_reason
      FROM payments p JOIN visits v ON v.id = p.visit_id
      WHERE p.prepaid_id = ?
    ''', [id]);
    return [
      for (final e in entries)
        PrepaidLine(
          entryId: e['id'] as int,
          date: e['entry_date'] as String,
          amount: (e['amount'] as num).toDouble(),
          label: PrepaidEntryType.values.firstWhere((t) => t.dbValue == e['type']).label,
          method: switch (e['payment_method']) {
            final String m => PaymentMethodX.fromString(m),
            _ => null,
          },
          visitId: e['visit_id'] as int?,
          note: e['note'] as String?,
          cancelReason: e['cancelled_date'] == null ? null : e['cancel_reason'] as String? ?? '',
        ),
      for (final u in uses)
        PrepaidLine(
          date: u['payment_date'] as String,
          amount: -(u['amount'] as num).toDouble(),
          label: 'Paid bill #${u['visit_id']}',
          visitId: u['visit_id'] as int,
          cancelReason: u['cancelled_date'] != null
              ? u['cancel_reason'] as String? ?? ''
              : u['payment_status'] == PaymentStatus.cancelled.dbValue
                  ? u['bill_reason'] as String? ?? ''
                  : null,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<void> addCredit(int customerId, double amount, PaymentMethod method,
      {String? note}) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) => addCreditIn(txn, customerId, amount, method, note: note));
  }

  /// Gives back up to all that is left.
  Future<void> refund(int id, double amount, PaymentMethod method, String reason) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      _checkAmount(amount);
      await record(txn, id, PrepaidEntryType.refunded, -amount, method: method, note: reason);
      await _checkBalance(txn, id);
    });
  }

  /// Takes back an entry made by mistake. It stays in the history.
  Future<void> cancelEntry(int entryId, String reason) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      final rows = await txn.query('prepaid_entries',
          where: 'id = ? AND cancelled_date IS NULL', whereArgs: [entryId]);
      if (rows.isEmpty) throw const BillException('This was already cancelled.');
      await txn.update('prepaid_entries',
          {'cancelled_date': DateTime.now().toIso8601String(), 'cancel_reason': reason},
          where: 'id = ?', whereArgs: [entryId]);
      await _checkBalance(txn, rows.single['prepaid_id'] as int);
    });
  }

  // ── Inside another change ────────────────────────────────────────────────

  static Future<void> addCreditIn(
      Transaction txn, int customerId, double amount, PaymentMethod? method,
      {PrepaidEntryType type = PrepaidEntryType.received, int? visitId, String? note}) async {
    _checkAmount(amount);
    final found = await txn.query('prepaid',
        columns: ['id'],
        where: "kind = 'CREDIT' AND customer_id = ?",
        whereArgs: [customerId]);
    final id = found.isNotEmpty
        ? found.first['id'] as int
        : await txn.insert(
            'prepaid',
            Prepaid(
              kind: PrepaidKind.credit,
              customerId: customerId,
              createdDate: DateTime.now().toIso8601String(),
            ).toMap());
    await record(txn, id, type, amount, method: method, visitId: visitId, note: note);
  }

  /// Adds one entry. A [method] means that money changed hands, so it counts in
  /// that day's collected money.
  static Future<void> record(Transaction txn, int id, PrepaidEntryType type, double amount,
      {PaymentMethod? method, int? visitId, String? note}) async {
    final now = DateTime.now().toIso8601String();
    await txn.insert('prepaid_entries', {
      'prepaid_id': id,
      'entry_date': now,
      'amount': amount,
      'type': type.dbValue,
      'payment_method': method?.dbValue,
      'visit_id': visitId,
      'note': note,
      'created_date': now,
    });
  }

  /// Call it after saving payments made with prepaid money. Throws, so that
  /// nothing is saved, when that isn't allowed.
  static Future<void> verifyUse(Transaction txn, int id, int customerId) async {
    final prepaid = await _get(txn, id);
    if (prepaid.kind != PrepaidKind.voucher && prepaid.customerId != customerId) {
      throw const BillException('This prepaid money belongs to another customer.');
    }
    await _checkBalance(txn, id);
  }

  /// Takes back what [visitId] added, because that bill is being cancelled.
  static Future<void> cancelFromVisit(Transaction txn, int visitId, String reason) async {
    final rows = await txn.query('prepaid_entries',
        where: 'visit_id = ? AND cancelled_date IS NULL', whereArgs: [visitId]);
    if (rows.isEmpty) return;
    await txn.update('prepaid_entries',
        {'cancelled_date': DateTime.now().toIso8601String(), 'cancel_reason': reason},
        where: 'visit_id = ? AND cancelled_date IS NULL', whereArgs: [visitId]);
    for (final id in {for (final r in rows) r['prepaid_id'] as int}) {
      await _checkBalance(txn, id,
          problem: 'Money from this bill was kept as credit and has been used since. '
              'Cancel the bill that used it first.');
    }
  }

  static void _checkAmount(double amount) {
    if (!amount.isFinite || amount <= 0) {
      throw const BillException('Enter an amount above ₹0.');
    }
  }

  static Future<void> _checkBalance(Transaction txn, int id, {String? problem}) async {
    final prepaid = await _get(txn, id);
    if (prepaid.balance >= -BillState.tolerance) return;
    throw BillException(problem ??
        'There is ${AppFormatters.formatCurrency(-prepaid.balance)} too little left for that.');
  }
}
