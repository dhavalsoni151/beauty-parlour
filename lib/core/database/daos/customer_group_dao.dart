import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';
import '../../models/customer_group.dart';
import '../app_database.dart';
import 'db_exceptions.dart';

class CustomerGroupDao {
  /// Every group by name, with how many active customers are in it.
  Future<List<CustomerGroup>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT g.id, g.name, COUNT(c.id) AS count
      FROM customer_groups g
      LEFT JOIN customer_group_members m ON m.group_id = g.id
      LEFT JOIN customers c ON c.id = m.customer_id AND c.is_active = 1
      GROUP BY g.id
      ORDER BY g.name COLLATE NOCASE
    ''');
    return rows.map(CustomerGroup.fromMap).toList();
  }

  /// The groups of each customer who is in any.
  Future<Map<int, Set<int>>> getMemberships() async {
    final db = await AppDatabase.instance.database;
    final groups = <int, Set<int>>{};
    for (final row in await db.query('customer_group_members')) {
      groups.putIfAbsent(row['customer_id'] as int, () => {}).add(row['group_id'] as int);
    }
    return groups;
  }

  /// Adds a group called [name], or renames the one with [id]. Returns its id.
  Future<int> save(String name, {int? id}) async {
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      final same = await txn.query('customer_groups',
          columns: ['id'], where: 'name = ? COLLATE NOCASE AND id != ?', whereArgs: [name, id ?? 0]);
      if (same.isNotEmpty) {
        throw DuplicateException(
            tr('There is already a group called {group}.', {'group': name}));
      }
      if (id == null) {
        return txn.insert('customer_groups',
            {'name': name, 'created_date': DateTime.now().toIso8601String()});
      }
      await txn.update('customer_groups', {'name': name}, where: 'id = ?', whereArgs: [id]);
      return id;
    });
  }

  /// Deletes the group. Its customers stay.
  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      await txn.delete('customer_group_members', where: 'group_id = ?', whereArgs: [id]);
      await txn.delete('customer_groups', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> setMember(int groupId, int customerId, bool isMember) async {
    final db = await AppDatabase.instance.database;
    if (isMember) {
      await _add(db, groupId, customerId);
    } else {
      await db.delete('customer_group_members',
          where: 'group_id = ? AND customer_id = ?', whereArgs: [groupId, customerId]);
    }
  }

  /// Makes [groups] the only ones the customer is in.
  static Future<void> setGroups(DatabaseExecutor db, int customerId, Set<int> groups) async {
    await db.delete('customer_group_members', where: 'customer_id = ?', whereArgs: [customerId]);
    for (final group in groups) {
      await _add(db, group, customerId);
    }
  }

  static Future<void> _add(DatabaseExecutor db, int groupId, int customerId) => db.insert(
      'customer_group_members', {'group_id': groupId, 'customer_id': customerId},
      conflictAlgorithm: ConflictAlgorithm.ignore);
}
