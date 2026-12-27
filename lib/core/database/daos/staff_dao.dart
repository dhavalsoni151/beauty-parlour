import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';
import '../../models/staff.dart';
import '../app_database.dart';
import 'db_exceptions.dart';

class StaffDao {
  /// Those who work here now come first, by name.
  Future<List<Staff>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('staff', orderBy: 'is_active DESC, name COLLATE NOCASE');
    return rows.map(Staff.fromMap).toList();
  }

  /// Adds [staff], or changes their details. Bills keep the commission they
  /// were saved with.
  Future<int> save(Staff staff) async {
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      final same = await txn.query('staff',
          columns: ['id'],
          where: 'name = ? COLLATE NOCASE AND id != ?',
          whereArgs: [staff.name, staff.id ?? 0]);
      if (same.isNotEmpty) {
        throw DuplicateException(tr('There is already someone called {staff}.',
            {'staff': staff.name}));
      }
      if (staff.id == null) return txn.insert('staff', staff.toMap());
      await txn.update('staff', staff.toMap(), where: 'id = ?', whereArgs: [staff.id]);
      return staff.id!;
    });
  }

  /// Only for someone added by mistake.
  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      if (await isLinked(txn, 'staff_id', id, const ['visit_services', 'appointment_services'])) {
        throw InUseException(tr('This person is on a bill or an appointment, so they cannot '
            'be deleted. Turn off Works Here instead.'));
      }
      await txn.delete('staff', where: 'id = ?', whereArgs: [id]);
    });
  }

  static Future<double> commissionOf(DatabaseExecutor db, int id) async {
    final rows =
        await db.query('staff', columns: ['commission'], where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? 0 : (rows.first['commission'] as num).toDouble();
  }
}
