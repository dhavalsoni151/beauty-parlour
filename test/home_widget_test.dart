import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

const _source = 'android/app/src/main/kotlin/com/beautyparlour/beauty_parlour/TodayWidget.kt';

/// The Android widget reads the database in Kotlin, which these tests can't
/// run. They run its queries instead, so a schema change can't break it unseen.
void main() {
  useTestDatabase();

  test("the widget's query lists today's open appointments", () async {
    final kotlin = File(_source).readAsStringSync();
    final query = RegExp(r'val query = """(.*?)"""', dotAll: true).firstMatch(kotlin)![1]!;
    final names = RegExp(r'\$\{if \(showNames\)[^}]*\}');
    expect(names.allMatches(query), hasLength(1));

    final customer = await addBillCustomer();
    Future<void> book(String time, {AppointmentStatus status = AppointmentStatus.pending}) =>
        AppointmentDao().insert(Appointment(
            customerId: customer,
            serviceNameSnapshot: 'Cut',
            appointmentDate: '2026-01-15',
            startTime: time,
            status: status,
            createdDate: billDate));
    await book('15:00');
    await book('09:30');
    await book('11:00', status: AppointmentStatus.cancelled);
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery(query.replaceAll(names, "''"), ['2026-01-15']);
    expect([for (final r in rows) r.values.toList()], [
      ['09:30', 'Cut', ''],
      ['15:00', 'Cut', ''],
    ]);
    final named = await db.rawQuery(query.replaceAll(names, 'c.name'), ['2026-01-15']);
    expect(named.first.values.last, 'Asha');
  });

  test('names are hidden until turned on, and the choice stays on this phone', () async {
    final settings = SettingsProvider();
    await settings.loadSettings();
    expect(settings.widgetShowsNames, isFalse);
    await settings.setWidgetShowsNames(true);

    final kotlin = File(_source).readAsStringSync();
    final query = RegExp(r'"(SELECT 1 FROM settings[^"]*)"').firstMatch(kotlin)![1]!;
    final db = await AppDatabase.instance.database;
    expect(await db.rawQuery(query), hasLength(1));

    final backup = await BackupService().exportAllData();
    expect((backup['settings'] as List).any((r) => (r as Map)['key'] == 'widget_show_names'), isFalse);
  });
}
