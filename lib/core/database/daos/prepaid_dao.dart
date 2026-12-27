import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';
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
  /// What is left of the prepaid row [x], what it paid, and whether it was ended.
  static String _figures(String x) => '''
    (SELECT COALESCE(SUM(e.amount), 0) FROM prepaid_entries e
      WHERE e.prepaid_id = $x.id AND e.cancelled_date IS NULL)
    - (SELECT COALESCE(SUM(p.amount), 0) FROM payments p JOIN visits v ON v.id = p.visit_id
      WHERE p.prepaid_id = $x.id AND p.cancelled_date IS NULL AND ${notCancelled('v')}) AS balance,
    (SELECT COUNT(*) FROM payments p JOIN visits v ON v.id = p.visit_id
      WHERE p.prepaid_id = $x.id AND p.cancelled_date IS NULL AND ${notCancelled('v')}) AS uses,
    (SELECT COALESCE(SUM(p.amount), 0) FROM payments p JOIN visits v ON v.id = p.visit_id
      WHERE p.prepaid_id = $x.id AND p.cancelled_date IS NULL AND ${notCancelled('v')}) AS used,
    (SELECT COUNT(*) FROM prepaid_entries e WHERE e.prepaid_id = $x.id
      AND e.type = 'ENDED' AND e.cancelled_date IS NULL) AS is_ended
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
    if (found.isEmpty) throw BillException(tr('This prepaid money no longer exists.'));
    return found.single;
  }

  Future<Prepaid> get(int id) async => _get(await AppDatabase.instance.database, id);

  /// The customer's credit, or null when they never had any.
  Future<Prepaid?> getCredit(int customerId) async {
    final db = await AppDatabase.instance.database;
    return (await _find(db, "x.kind = 'CREDIT' AND x.customer_id = ?", [customerId])).firstOrNull;
  }

  /// Everything a bill of this customer can be paid with. With [appointmentId],
  /// that includes the advance for that appointment or its booking, and with [vouchers] those
  /// with these ids, whoever bought them.
  Future<List<Prepaid>> getUsable(int customerId,
      {int? appointmentId, Set<int> vouchers = const {}}) async {
    final db = await AppDatabase.instance.database;
    final all = await _find(db, """
      x.customer_id = ?1 AND (x.kind = 'CREDIT' OR (x.kind = 'ADVANCE' AND x.appointment_id = ?2)
        OR (x.kind = 'BOOKING' AND x.booking_id =
          (SELECT a.booking_id FROM appointments a WHERE a.id = ?2)))
        OR (x.kind = 'VOUCHER' AND x.id IN (${vouchers.join(',')}))
    """, [customerId, appointmentId]);
    return [for (final p in all) if (p.balance > BillState.tolerance) p];
  }

  // ── Packages ─────────────────────────────────────────────────────────────

  /// Sells several sessions of one service and records what is [paid] now,
  /// which can be less than the price. Returns the package's id.
  Future<int> sellPackage({
    required int customerId,
    required int serviceId,
    required String serviceName,
    required int sessions,
    required double price,
    required String expiryDate,
    double paid = 0,
    PaymentMethod method = PaymentMethod.cash,
    String? note,
  }) async {
    if (sessions < 1 || !price.isFinite || price < sessions) {
      throw BillException(tr('A package needs at least one session, each worth ₹1 or more.'));
    }
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      final id = await txn.insert(
          'prepaid',
          Prepaid(
            kind: PrepaidKind.package,
            customerId: customerId,
            serviceId: serviceId,
            serviceName: serviceName,
            sessions: sessions,
            price: price,
            expiryDate: expiryDate,
            createdDate: DateTime.now().toIso8601String(),
          ).toMap());
      if (paid != 0) await _payPackage(txn, id, paid, method, note);
      return id;
    });
  }

  /// Receives more of a package's price.
  Future<void> payPackage(int id, double amount, PaymentMethod method, {String? note}) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) => _payPackage(txn, id, amount, method, note));
  }

  static Future<void> _payPackage(
      Transaction txn, int id, double amount, PaymentMethod method, String? note) async {
    _checkAmount(amount);
    final unpaid = (await _get(txn, id)).unpaid;
    if (amount > unpaid + BillState.tolerance) {
      throw BillException(unpaid < BillState.tolerance
          ? tr('Nothing is left to pay for this package.')
          : tr('Only {unpaid} is left to pay for this package.',
              {'unpaid': AppFormatters.formatCurrency(unpaid)}));
    }
    await record(txn, id, PrepaidEntryType.received, amount, method: method, note: note);
  }

  Future<void> setExpiry(int id, String expiryDate) async {
    final db = await AppDatabase.instance.database;
    await db.update('prepaid', {'expiry_date': expiryDate}, where: 'id = ?', whereArgs: [id]);
  }

  /// Ends a package, even an expired one. [giveBack] of what is left is returned
  /// to the customer, and the parlour keeps the rest.
  Future<void> endPackage(int id, double giveBack, PaymentMethod method, String reason) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      final package = await _get(txn, id);
      if (package.kind != PrepaidKind.package ||
          (package.isEnded && package.balance <= BillState.tolerance)) {
        throw BillException(tr('This package was already ended.'));
      }
      if (giveBack != 0) {
        _checkAmount(giveBack);
        await record(txn, id, PrepaidEntryType.refunded, -giveBack, method: method, note: reason);
        await _checkBalance(txn, id);
      }
      await record(txn, id, PrepaidEntryType.ended, giveBack - package.balance, note: reason);
    });
  }

  /// Packages with something left, the first to expire first. That includes
  /// expired ones, which can be extended or ended.
  Future<List<Prepaid>> getOpenPackages({int? customerId}) async {
    final db = await AppDatabase.instance.database;
    final all = await _find(db, "x.kind = 'PACKAGE' AND (?1 IS NULL OR x.customer_id = ?1)",
        [customerId]);
    return [
      for (final p in all)
        if (p.sessionsLeft > 0 || p.balance > BillState.tolerance) p,
    ]..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));
  }

  /// The last package sold for a service, to suggest the same again.
  Future<Prepaid?> getLastPackage(int serviceId) async {
    final db = await AppDatabase.instance.database;
    return (await _find(db, "x.kind = 'PACKAGE' AND x.service_id = ?", [serviceId])).lastOrNull;
  }

  // ── Vouchers ─────────────────────────────────────────────────────────────

  /// Sells a voucher for [value], paid in full, and returns its id. The buyer is
  /// a customer or just a name, and anyone with the code can use it.
  Future<int> sellVoucher({
    required double value,
    required String expiryDate,
    required PaymentMethod method,
    int? customerId,
    String? buyer,
    String Function() newCode = Prepaid.newCode,
  }) async {
    _checkAmount(value);
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      var code = newCode();
      while ((await _find(txn, 'x.code = ?', [code])).isNotEmpty) {
        code = newCode();
      }
      final id = await txn.insert(
          'prepaid',
          Prepaid(
            kind: PrepaidKind.voucher,
            customerId: customerId,
            code: code,
            buyer: buyer,
            price: value,
            expiryDate: expiryDate,
            createdDate: DateTime.now().toIso8601String(),
          ).toMap());
      await record(txn, id, PrepaidEntryType.received, value, method: method);
      return id;
    });
  }

  /// The voucher with a code as someone typed it, or null.
  Future<Prepaid?> findVoucher(String code) async {
    final db = await AppDatabase.instance.database;
    return (await _find(db, "x.kind = 'VOUCHER' AND x.code = ?", [Prepaid.normaliseCode(code)]))
        .firstOrNull;
  }

  /// Vouchers with money left, the first to expire first.
  Future<List<Prepaid>> getOpenVouchers() async {
    final db = await AppDatabase.instance.database;
    final all = await _find(db, "x.kind = 'VOUCHER'", const []);
    return [for (final p in all) if (p.balance > BillState.tolerance) p]
      ..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));
  }

  /// Returns the whole value of a voucher that no bill has used.
  Future<void> giveBackVoucher(int id, PaymentMethod method, String reason) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      final voucher = await _get(txn, id);
      if (voucher.uses > 0) {
        throw BillException(tr('Part of this voucher was used, so it cannot be given back.'));
      }
      _checkAmount(voucher.balance);
      await record(txn, id, PrepaidEntryType.refunded, -voucher.balance,
          method: method, note: reason);
    });
  }

  /// How much of [payments] is package sessions. No discount applies to those.
  static Future<double> sessionsIn(DatabaseExecutor db, List<Payment> payments) async {
    var total = 0.0;
    for (final p in payments) {
      if (p.prepaidId case final id? when !p.isCancelled) {
        if ((await _get(db, id)).kind == PrepaidKind.package) total += p.amount;
      }
    }
    return total;
  }

  /// Throws when a bill has a payment with a session but not that service.
  static Future<void> verifySessionLines(Transaction txn, int visitId) async {
    final missing = await txn.rawQuery('''
      SELECT x.service_name FROM payments p JOIN prepaid x ON x.id = p.prepaid_id
      WHERE p.visit_id = ? AND p.cancelled_date IS NULL AND x.kind = 'PACKAGE'
        AND NOT EXISTS (SELECT 1 FROM visit_services s WHERE s.visit_id = p.visit_id
          AND s.service_id = x.service_id AND s.total >= p.amount - ${BillState.tolerance})
    ''', [visitId]);
    if (missing.isEmpty) return;
    throw BillException(tr('{service_name} was paid with a package session. '
        'Cancel that payment before changing it.', {'service_name': missing.first['service_name']}));
  }

  /// What is left of the advance for the appointment [a], an alias in a query.
  static String advanceFor(String a) => '''
    COALESCE((SELECT balance FROM (SELECT ${_figures('x')} FROM prepaid x
      WHERE x.kind = 'ADVANCE' AND x.appointment_id = $a.id)), 0) AS advance
  ''';

  /// What is held for the bridal booking [b], an alias in a query.
  static String heldFor(String b) => '''
    COALESCE((SELECT balance FROM (SELECT ${_figures('x')} FROM prepaid x
      WHERE x.kind = 'BOOKING' AND x.booking_id = $b.id)), 0) AS held
  ''';

  /// The money received for a bridal booking, or null when none was.
  Future<Prepaid?> getBookingMoney(int bookingId) async =>
      _bookingMoney(await AppDatabase.instance.database, bookingId);

  static Future<Prepaid?> _bookingMoney(DatabaseExecutor db, int bookingId) async =>
      (await _find(db, "x.kind = 'BOOKING' AND x.booking_id = ?", [bookingId])).firstOrNull;

  /// Takes money for a bridal booking. The bills of its events use it.
  Future<void> addBookingMoney(int bookingId, double amount, PaymentMethod method,
      {String? note}) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      _checkAmount(amount);
      final id = (await _bookingMoney(txn, bookingId))?.id ??
          await txn.insert(
              'prepaid',
              Prepaid(
                kind: PrepaidKind.booking,
                customerId: (await txn.query('bookings',
                        columns: ['customer_id'], where: 'id = ?', whereArgs: [bookingId]))
                    .single['customer_id'] as int,
                bookingId: bookingId,
                createdDate: DateTime.now().toIso8601String(),
              ).toMap());
      await record(txn, id, PrepaidEntryType.received, amount, method: method, note: note);
    });
  }

  /// The advance for an appointment, or null when none was taken.
  Future<Prepaid?> getAdvance(int appointmentId) async =>
      _advance(await AppDatabase.instance.database, appointmentId);

  static Future<Prepaid?> _advance(DatabaseExecutor db, int appointmentId) async =>
      (await _find(db, "x.kind = 'ADVANCE' AND x.appointment_id = ?", [appointmentId])).firstOrNull;

  /// The customer's advances that aren't used or settled yet.
  Future<List<Prepaid>> getOpenAdvances(int customerId) async {
    final db = await AppDatabase.instance.database;
    final all = await _find(db, "x.kind = 'ADVANCE' AND x.customer_id = ?", [customerId]);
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
          type: PrepaidEntryType.values.firstWhere((t) => t.dbValue == e['type']),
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
          label: tr('Paid bill #{visit_id}', {'visit_id': u['visit_id']}),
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

  /// Takes money for an appointment that is still booked.
  Future<void> addAdvance(int appointmentId, double amount, PaymentMethod method,
      {String? note}) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      _checkAmount(amount);
      final booked = await txn.query('appointments',
          columns: ['customer_id'],
          where: "id = ? AND status = 'PENDING'",
          whereArgs: [appointmentId]);
      if (booked.isEmpty) {
        throw BillException(tr('An advance can only be taken for a booked appointment.'));
      }
      final id = (await _advance(txn, appointmentId))?.id ??
          await txn.insert(
              'prepaid',
              Prepaid(
                kind: PrepaidKind.advance,
                customerId: booked.single['customer_id'] as int,
                appointmentId: appointmentId,
                createdDate: DateTime.now().toIso8601String(),
              ).toMap());
      await record(txn, id, PrepaidEntryType.received, amount, method: method, note: note);
    });
  }

  /// Makes all that is left of an advance the customer's credit.
  Future<void> moveToCredit(int id, String note) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async => _moveToCredit(txn, await _get(txn, id), note));
  }

  /// Keeps all that is left, such as when an appointment was missed. It was
  /// collected when it was received, and is never a sale.
  Future<void> keep(int id, String note) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      final prepaid = await _get(txn, id);
      _checkAmount(prepaid.balance);
      await record(txn, id, PrepaidEntryType.kept, -prepaid.balance, note: note);
    });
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
      if (rows.isEmpty) throw BillException(tr('This was already cancelled.'));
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
  /// nothing is saved, when that isn't allowed. [amount] was paid on [date].
  static Future<void> verifyUse(Transaction txn, int id, int customerId,
      {required double amount, required String date}) async {
    final prepaid = await _get(txn, id);
    if (prepaid.kind != PrepaidKind.voucher && prepaid.customerId != customerId) {
      throw BillException(tr('This prepaid money belongs to another customer.'));
    }
    // As it was before this payment.
    final before = Prepaid.fromMap({
      ...prepaid.toMap(),
      'balance': prepaid.balance + amount,
      'uses': prepaid.uses - 1,
      'used': prepaid.used - amount,
      'is_ended': prepaid.isEnded ? 1 : 0,
    });
    final problem = before.problemOn(date);
    if (problem != null) {
      throw BillException('${prepaid.serviceName ?? tr('Voucher {codeLabel}',
          {'codeLabel': prepaid.codeLabel})}: $problem');
    }
    if (prepaid.kind == PrepaidKind.package &&
        (amount - before.sessionValue).abs() > BillState.tolerance) {
      throw BillException(tr('The package was changed. Please choose its session again.'));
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
          problem: tr('Money from this bill was kept as credit and has been used since. '
              'Cancel the bill that used it first.'));
    }
  }

  static Future<void> _moveToCredit(Transaction txn, Prepaid from, String note,
      {int? visitId}) async {
    await addCreditIn(txn, from.customerId!, from.balance, null,
        type: PrepaidEntryType.moved, visitId: visitId, note: note);
    await record(txn, from.id!, PrepaidEntryType.moved, -from.balance,
        visitId: visitId, note: note);
  }

  /// Call it once an appointment has its bill: what is left of the advance
  /// becomes credit. Cancelling that bill puts it back.
  static Future<void> settleAdvanceOnBill(Transaction txn, int appointmentId, int visitId) async {
    final advance = await _advance(txn, appointmentId);
    if (advance == null || advance.balance <= BillState.tolerance) return;
    await _moveToCredit(txn, advance, tr('Left of an advance, bill #{visitId}',
        {'visitId': visitId}), visitId: visitId);
  }

  static void _checkAmount(double amount) {
    if (!amount.isFinite || amount <= 0) {
      throw BillException(tr('Enter an amount above ₹0.'));
    }
  }

  static Future<void> _checkBalance(Transaction txn, int id, {String? problem}) async {
    final prepaid = await _get(txn, id);
    if (prepaid.balance >= -BillState.tolerance) return;
    throw BillException(problem ??
        tr('There is {balance} too little left for that.',
            {'balance': AppFormatters.formatCurrency(-prepaid.balance)}));
  }
}
