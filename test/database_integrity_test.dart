import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/bills.dart';
import 'support/test_database.dart';
import 'support/version1_schema.dart';

const _date = '2026-01-15T10:00:00.000';

Future<Database> _db() => AppDatabase.instance.database;

Future<Map<String, Object?>> _row(String table, int id) async =>
    (await (await _db()).query(table, where: 'id = ?', whereArgs: [id])).single;

Future<List<Object?>> _brokenLinks() async =>
    (await _db()).rawQuery('PRAGMA foreign_key_check');

Future<bool> _foreignKeysOn() async =>
    (await (await _db()).rawQuery('PRAGMA foreign_keys')).single['foreign_keys'] == 1;

/// Creates a database file from the first version of the app, before the app
/// opens it.
Future<void> _version1Database(String folder, [Future<void> Function(Database)? fill]) async {
  final db = await databaseFactory.openDatabase(
    join(folder, 'beauty_parlour.db'),
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (db, _) async {
        for (final sql in version1Tables) {
          await db.execute(sql);
        }
      },
    ),
  );
  await db.insert('customers', {'id': 1, 'name': 'Asha', 'created_date': _date});
  await db.insert('categories', {'id': 1, 'name': 'Rica Wax', 'created_date': _date});
  await db.insert('services',
      {'id': 1, 'category_id': 1, 'name': 'Full Arms', 'default_price': 300, 'created_date': _date});
  await db.insert('visits',
      {'id': 1, 'customer_id': 1, 'visit_date': _date, 'subtotal': 300, 'final_total': 300, 'created_date': _date});
  await db.insert('visit_services',
      {'id': 1, 'visit_id': 1, 'service_id': 1, 'service_name_snapshot': 'Full Arms', 'price': 300, 'total': 300});
  await db.insert('payments', {'id': 1, 'visit_id': 1, 'payment_date': _date, 'amount': 300});
  await fill?.call(db);
  await db.close();
}

/// Table → its columns, as name, type and whether a value is required.
Future<Map<String, Set<String>>> _tables() async {
  final db = await _db();
  final names = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'");
  return {
    for (final n in names)
      n['name'] as String: {
        for (final c in await db.rawQuery('PRAGMA table_info(${n['name']})'))
          '${c['name']} ${c['type']} ${c['notnull']}'
      }
  };
}

Future<Set<Object?>> _indexes() async => (await (await _db()).rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' AND name NOT LIKE 'sqlite_%'"))
    .map((r) => r['name'])
    .toSet();

/// Category 1, service type 1 and service 1, not used by anything yet.
Future<void> _addCatalogue() async {
  final db = await _db();
  await db.insert('categories', {'id': 1, 'name': 'Wax', 'created_date': _date});
  await db.insert('service_types',
      {'id': 1, 'category_id': 1, 'name': 'Rica', 'created_date': _date});
  await db.insert('services', {
    'id': 1, 'category_id': 1, 'service_type_id': 1, 'name': 'Full Arms',
    'default_price': 300, 'created_date': _date,
  });
}

void main() {
  final tempDir = useTestDatabase();

  group('upgrade from version 1', () {
    test('ends with the same tables as a new install', () async {
      final newTables = await _tables();
      final newIndexes = await _indexes();
      await AppDatabase.instance.close();
      await databaseFactory.deleteDatabase(join(tempDir().path, 'beauty_parlour.db'));

      await _version1Database(tempDir().path);
      final upgraded = await _tables();
      // Version 1 didn't require a display order on categories. Harmless, so kept.
      upgraded['categories']!
        ..remove('display_order INTEGER 0')
        ..add('display_order INTEGER 1');

      expect(upgraded, newTables);
      expect(await _indexes(), containsAll(newIndexes));
    });

    test('keeps the bills and turns foreign keys on', () async {
      await _version1Database(tempDir().path);
      expect((await _row('visits', 1))['final_total'], 300);
      expect((await _row('payments', 1))['amount'], 300);
      final line = await _row('visit_services', 1);
      expect(line['service_id'], 1);
      expect(line['service_name_snapshot'], 'Full Arms');
      expect(await SettingsDao().getSetting('parlour_name'), 'Priyanka Beauty Parlour');
      expect(await _brokenLinks(), isEmpty);
      expect(await _foreignKeysOn(), isTrue);
    });

    test('repairs broken links without deleting anything', () async {
      await _version1Database(tempDir().path, (db) async {
        await db.insert('visit_services',
            {'id': 2, 'visit_id': 1, 'service_id': 99, 'service_name_snapshot': 'Gone', 'price': 50, 'total': 50});
        for (final id in [2, 3]) {
          await db.insert('visits',
              {'id': id, 'customer_id': 77, 'visit_date': _date, 'subtotal': 100, 'final_total': 100, 'created_date': _date});
        }
        await db.insert('payments', {'id': 2, 'visit_id': 88, 'payment_date': _date, 'amount': 40});
        await db.insert('expenses',
            {'id': 1, 'expense_category_id': 66, 'expense_date': _date, 'description': 'Rent', 'amount': 500, 'created_date': _date});
      });

      final line = await _row('visit_services', 2);
      expect(line['service_id'], isNull);
      expect(line['service_name_snapshot'], 'Gone');
      expect(line['total'], 50);
      expect(await _row('customers', 77),
          allOf(containsPair('name', 'Unknown customer 77'), containsPair('is_active', 0)));
      expect((await _row('expense_categories', 66))['name'], 'Unknown category 66');
      // A payment can't be matched to a missing bill, so it is only kept.
      expect((await _row('payments', 2))['amount'], 40);
      expect(await _brokenLinks(), hasLength(1));
    });

    test('duplicate categories in old data do not stop it', () async {
      await _version1Database(tempDir().path, (db) async {
        await db.insert('categories', {'id': 2, 'name': 'Hair', 'created_date': _date});
        await db.insert('categories', {'id': 3, 'name': 'Hair', 'created_date': _date});
      });
      expect(await _indexes(), isNot(contains('ux_categories_name_active')));
      expect(await _indexes(), contains('ux_services_cat_type_name'));
    });

    test('a failure is reported and changes nothing', () async {
      final path = join(tempDir().path, 'beauty_parlour.db');
      await _version1Database(tempDir().path, (db) async {
        // Something unexpected in the way of a new table.
        await db.execute('CREATE VIEW packages AS SELECT 1 AS id');
      });
      await expectLater(_db(), throwsA(isA<DatabaseException>()));

      final db = await databaseFactory.openDatabase(path);
      expect(await db.getVersion(), 1);
      expect(await db.query('visit_services'), hasLength(1));
      await db.execute('DROP VIEW packages');
      await db.close();
      expect((await _row('visits', 1))['final_total'], 300, reason: 'the next try works');
    });
  });

  group('foreign keys', () {
    test('a row pointing to a missing record is refused', () async {
      final db = await _db();
      await expectLater(
        db.insert('payments', {'visit_id': 5, 'payment_date': _date, 'amount': 10}),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('a bill can be edited', () async {
      final id = await addBill();
      final visit = (await VisitDao().get(id))!;
      await VisitDao().updateVisit(visit, [billLine(1000)]);
      expect(await _brokenLinks(), isEmpty);
    });

    test('are on again after a restore, and after one that fails', () async {
      await addBill();
      final file = jsonDecode(jsonEncode(await BackupService().exportAllData()))
          as Map<String, dynamic>;
      await BackupService().importData(file);
      expect(await _foreignKeysOn(), isTrue);

      (file['customers'] as List).add({'id': 2, 'no_such_column': 1});
      await expectLater(BackupService().importData(file), throwsA(anything));
      expect(await _foreignKeysOn(), isTrue);
    });

    for (final schemaVersion in [1, 8]) {
      test('a version $schemaVersion backup with broken links is repaired', () async {
        await BackupService().importData({
          'version': schemaVersion,
          if (schemaVersion > 1) 'schemaVersion': schemaVersion,
          'customers': <Object>[],
          'categories': <Object>[],
          'services': [
            {'id': 1, 'category_id': 9, 'name': 'Cut', 'default_price': 100, 'created_date': _date}
          ],
          'visits': [
            {'id': 1, 'customer_id': 7, 'visit_date': _date, 'subtotal': 100, 'final_total': 100, 'created_date': _date}
          ],
          'visit_services': [
            {'id': 1, 'visit_id': 1, 'service_id': 5, 'service_name_snapshot': 'Gone', 'price': 100, 'total': 100}
          ],
          'payments': <Object>[],
        });
        expect((await _row('visit_services', 1))['service_id'], isNull);
        expect((await _row('customers', 7))['name'], 'Unknown customer 7');
        expect((await _row('categories', 9))['name'], 'Unknown category 9');
        expect(await _brokenLinks(), isEmpty);
      });
    }
  });

  group('deleting', () {
    /// Checks each delete is blocked while [table] is the only thing using the
    /// record, and works once that link is gone.
    Future<void> expectBlockedBy(String table) async {
      final db = await _db();
      final deletes = {
        'service_id': () => ServiceDao().delete(1),
        'service_type_id': () => ServiceTypeDao().delete(1),
        'category_id': () => CategoryDao().delete(1),
      };
      for (final MapEntry(key: link, value: delete) in deletes.entries) {
        await expectLater(delete(), throwsA(isA<InUseException>()), reason: link);
        await db.update(table, {link: null});
        await delete();
      }
    }

    const links = {'service_id': 1, 'service_type_id': 1, 'category_id': 1};

    test('unused services, types and categories can be deleted', () async {
      await _addCatalogue();
      await ServiceDao().delete(1);
      await ServiceTypeDao().delete(1);
      await CategoryDao().delete(1);
      expect(await (await _db()).query('categories'), isEmpty);
    });

    test('is blocked by a package', () async {
      await _addCatalogue();
      final db = await _db();
      await db.insert('packages',
          {'id': 1, 'name': 'Bridal', 'package_price': 1, 'start_date': _date, 'expiry_date': _date, 'created_date': _date});
      await db.insert('package_services',
          {'package_id': 1, 'service_name_snapshot': 'x', 'normal_price': 1, 'package_service_amount': 1, ...links});
      await expectBlockedBy('package_services');
    });

    for (final table in ['appointments', 'appointment_services']) {
      test('is blocked by $table', () async {
        await _addCatalogue();
        final db = await _db();
        await db.insert('customers', {'id': 1, 'name': 'Asha', 'created_date': _date});
        await db.insert('appointments', {
          'id': 1, 'customer_id': 1, 'appointment_date': '2026-01-15',
          'start_time': '10:00', 'created_date': _date,
          if (table == 'appointments') ...links,
        });
        if (table == 'appointment_services') {
          await db.insert(table,
              {'appointment_id': 1, 'service_name_snapshot': 'x', 'price': 1, 'total': 1, ...links});
        }
        await expectBlockedBy(table);
      });
    }

    test('an appointment is deleted completely or not at all', () async {
      final db = await _db();
      await db.insert('customers', {'id': 1, 'name': 'Asha', 'created_date': _date});
      await db.insert('appointments', {
        'id': 1, 'customer_id': 1, 'appointment_date': '2026-01-15',
        'start_time': '10:00', 'created_date': _date,
      });
      await db.insert('appointment_services',
          {'appointment_id': 1, 'service_name_snapshot': 'x', 'price': 1, 'total': 1});
      await failOn('DELETE ON appointments');
      await expectLater(AppointmentDao().delete(1), throwsA(anything));
      expect(await db.query('appointment_services'), hasLength(1));

      await db.execute('DROP TRIGGER fail');
      await AppointmentDao().delete(1);
      expect(await db.query('appointment_services'), isEmpty);
      expect(await db.query('appointments'), isEmpty);
    });
  });
}
