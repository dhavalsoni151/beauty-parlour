import '../../models/waiting_entry.dart';
import '../app_database.dart';

class WaitingListDao {
  /// Everyone waiting, the earliest wanted date first.
  Future<List<WaitingEntry>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT w.*, c.name AS customer_name, c.phone AS customer_phone
      FROM waiting_list w JOIN customers c ON c.id = w.customer_id
      ORDER BY w.from_date, w.id
    ''');
    final services = <int, Map<int, String>>{};
    for (final s in await db.query('waiting_list_services', orderBy: 'id')) {
      services.putIfAbsent(s['waiting_id'] as int, () => {})[s['service_id'] as int] =
          s['service_name_snapshot'] as String;
    }
    return [for (final r in rows) WaitingEntry.fromMap(r, services[r['id']] ?? const {})];
  }

  Future<WaitingEntry?> get(int id) async =>
      (await getAll()).where((e) => e.id == id).firstOrNull;

  /// Adds [entry], or replaces the saved one with the same id.
  /// With [isRemoved], puts back one that was deleted.
  Future<void> save(WaitingEntry entry, {bool isRemoved = false}) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      var id = entry.id;
      if (id == null || isRemoved) {
        id = await txn.insert('waiting_list', entry.toMap());
      } else {
        await txn.update('waiting_list', entry.toMap(), where: 'id = ?', whereArgs: [id]);
        await txn.delete('waiting_list_services', where: 'waiting_id = ?', whereArgs: [id]);
      }
      for (final MapEntry(:key, :value) in entry.services.entries) {
        await txn.insert('waiting_list_services',
            {'waiting_id': id, 'service_id': key, 'service_name_snapshot': value});
      }
    });
  }

  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      await txn.delete('waiting_list_services', where: 'waiting_id = ?', whereArgs: [id]);
      await txn.delete('waiting_list', where: 'id = ?', whereArgs: [id]);
    });
  }
}
