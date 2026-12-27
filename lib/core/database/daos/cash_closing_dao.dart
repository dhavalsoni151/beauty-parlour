import '../../models/cash_closing.dart';
import '../app_database.dart';
import 'bill_state.dart';

class CashClosingDao {
  /// Cash received and spent on the day in [day], an SQL expression.
  static String _cashOn(String day) => '''
    (SELECT COALESCE(SUM(p.amount), 0) FROM payments p
      JOIN visits v ON v.id = p.visit_id
      WHERE DATE(p.payment_date) = $day AND p.payment_method = 'CASH'
        AND p.cancelled_date IS NULL AND ${notCancelled('v')})
    + (SELECT COALESCE(SUM(e.amount), 0) FROM prepaid_entries e
      WHERE DATE(e.entry_date) = $day AND e.payment_method = 'CASH'
        AND e.cancelled_date IS NULL) AS received_now,
    (SELECT COALESCE(SUM(e.amount), 0) FROM expenses e
      WHERE DATE(e.expense_date) = $day AND e.payment_method = 'CASH') AS spent_now
  ''';

  static CashDay _day(String date, Map<String, Object?> row,
          {CashClosing? closing, CashClosing? previous}) =>
      CashDay(
        date: date,
        cashReceived: (row['received_now'] as num).toDouble(),
        cashSpent: (row['spent_now'] as num).toDouble(),
        closing: closing,
        previous: previous,
      );

  /// [date] is yyyy-MM-dd.
  Future<CashDay> getDay(String date) async {
    final db = await AppDatabase.instance.database;
    final cash = await db.rawQuery('SELECT ${_cashOn('?1')}', [date]);
    final closed =
        await db.query('cash_closings', where: 'closing_date = ?', whereArgs: [date]);
    final before = await db.query('cash_closings',
        where: 'closing_date < ?',
        whereArgs: [date],
        orderBy: 'closing_date DESC',
        limit: 1);
    return _day(
      date,
      cash.single,
      closing: closed.isEmpty ? null : CashClosing.fromMap(closed.single),
      previous: before.isEmpty ? null : CashClosing.fromMap(before.single),
    );
  }

  /// Every closed day, latest first.
  Future<List<CashDay>> getHistory() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT c.*, ${_cashOn('c.closing_date')}
      FROM cash_closings c ORDER BY c.closing_date DESC
    ''');
    return [
      for (final r in rows)
        _day(r['closing_date'] as String, r, closing: CashClosing.fromMap(r)),
    ];
  }

  /// Closes a day, or replaces its earlier closing.
  Future<void> save(CashClosing closing) async {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final updated = await txn.update(
          'cash_closings', {...closing.toMap(), 'updated_date': now},
          where: 'closing_date = ?', whereArgs: [closing.date]);
      if (updated == 0) {
        await txn.insert('cash_closings', {...closing.toMap(), 'created_date': now});
      }
    });
  }
}
