import 'package:sqflite/sqflite.dart';

import '../l10n/l10n.dart';

/// Repairs rows that point to a record which no longer exists. Call it with
/// foreign keys off, inside a transaction. No row is ever deleted:
///
///  * An optional link is cleared. Bills and appointments keep the names and
///    prices saved on them.
///  * A missing customer, category or expense category is added again as an
///    inactive "Unknown" record, so the bills and expenses that need it work.
///  * Anything else, such as a payment whose bill is gone, is left as it is.
Future<void> repairBrokenLinks(DatabaseExecutor db) async {
  // Adding a parent never breaks another link, so one pass is enough.
  final broken = await db.rawQuery('PRAGMA foreign_key_check');
  for (final row in broken) {
    final table = row['table'] as String;
    final parent = row['parent'] as String;
    final rowId = row['rowid'];
    final keys = await db.rawQuery('PRAGMA foreign_key_list($table)');
    final column = keys.firstWhere((k) => k['id'] == row['fkid'])['from'] as String;
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final required =
        columns.firstWhere((c) => c['name'] == column)['notnull'] == 1;

    if (!required) {
      await db.update(table, {column: null}, where: 'rowid = ?', whereArgs: [rowId]);
      continue;
    }
    final label = switch (parent) {
      'customers' => tr('Unknown customer'),
      'categories' || 'expense_categories' => tr('Unknown category'),
      _ => null,
    };
    if (label == null) continue;
    final child = await db.query(table,
        columns: [column], where: 'rowid = ?', whereArgs: [rowId]);
    final id = child.first[column];
    await db.insert(
      parent,
      {
        'id': id,
        'name': '$label $id',
        'is_active': 0,
        'created_date': DateTime.now().toIso8601String(),
      },
      // Several rows can need the same missing record.
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }
}
