import 'package:sqflite/sqflite.dart';

import '../../models/recurring_expense.dart';
import '../../models/visit_models.dart';
import '../../utils/formatters.dart';
import '../app_database.dart';
import 'db_exceptions.dart';

class RecurringExpenseDao {
  /// All of them, or only those due by [dueBy], the earliest date first.
  Future<List<RecurringExpense>> getAll({DateTime? dueBy}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT r.*, ec.name AS category_name
      FROM recurring_expenses r
      JOIN expense_categories ec ON ec.id = r.expense_category_id
      ${dueBy == null ? '' : 'WHERE r.next_date <= ?'}
      ORDER BY r.next_date, r.description, r.id
    ''', [if (dueBy != null) isoDate(dueBy)]);
    return rows.map(RecurringExpense.fromMap).toList();
  }

  Future<void> save(RecurringExpense item) async {
    final db = await AppDatabase.instance.database;
    if (item.id == null) {
      await db.insert('recurring_expenses',
          {...item.toMap(), 'created_date': DateTime.now().toIso8601String()});
    } else {
      await db.update('recurring_expenses', item.toMap(), where: 'id = ?', whereArgs: [item.id]);
    }
  }

  /// Expenses already added from it stay.
  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('recurring_expenses', where: 'id = ?', whereArgs: [id]);
  }

  /// Records [expense] for the next date of [item], and moves [item] on.
  Future<void> add(RecurringExpense item, Expense expense) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      await _moveOn(txn, item);
      await txn.insert('expenses', expense.toMap());
    });
  }

  /// Moves [item] on without recording an expense.
  Future<void> skip(RecurringExpense item) async {
    final db = await AppDatabase.instance.database;
    await _moveOn(db, item);
  }

  /// Works only from the date that the user was shown, so the same one can't
  /// be added twice.
  Future<void> _moveOn(DatabaseExecutor db, RecurringExpense item) async {
    final changed = await db.update(
      'recurring_expenses',
      {'next_date': isoDate(item.followingDate)},
      where: 'id = ? AND next_date = ?',
      whereArgs: [item.id, isoDate(item.nextDate)],
    );
    if (changed == 0) throw const RecurringExpenseException();
  }

  /// An expense that looks like the one due, entered by hand: the same category
  /// with the same description or amount, from a little before the date until
  /// the one after it.
  Future<Expense?> findSimilar(RecurringExpense item) async {
    final early = item.repeat == ExpenseRepeat.weekly ? 2 : 7;
    final due = item.nextDate;
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT * FROM expenses
      WHERE expense_category_id = ?
        AND (LOWER(TRIM(description)) = LOWER(TRIM(?)) OR amount = ?)
        AND DATE(expense_date) >= ? AND DATE(expense_date) < ?
      ORDER BY expense_date DESC LIMIT 1
    ''', [
      item.categoryId,
      item.description,
      item.amount,
      isoDate(DateTime(due.year, due.month, due.day - early)),
      isoDate(item.followingDate),
    ]);
    return rows.isEmpty ? null : Expense.fromMap(rows.first);
  }
}
