import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/message_template.dart';
import 'package:beauty_parlour/features/appointments/appointment_calendar.dart';
import 'package:beauty_parlour/features/appointments/appointment_dialogs.dart';
import 'package:beauty_parlour/features/appointments/appointment_form_screen.dart';
import 'package:beauty_parlour/features/appointments/appointments_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

final _today = DateUtils.dateOnly(DateTime.now());
String _day(int daysAhead) => isoDate(DateUtils.addDaysToDate(_today, daysAhead));

const _cut = AppointmentService(
    appointmentId: 0,
    serviceId: 1,
    categoryId: 1,
    categoryNameSnapshot: 'Hair',
    serviceNameSnapshot: 'Cut',
    price: 200,
    total: 200);

Appointment _on(int daysAhead) => Appointment(
    customerId: 1,
    categoryId: 1,
    serviceNameSnapshot: 'Cut',
    appointmentDate: _day(daysAhead),
    startTime: '10:00',
    createdDate: billDate);

/// Books Cut for Asha weekly, starting tomorrow.
Future<List<int>> _bookWeekly(int times) async {
  await addParlourData();
  return AppointmentDao()
      .insertAll([for (var i = 0; i < times; i++) _on(1 + i * 7)], services: [_cut]);
}

Future<List<(String, String, String)>> _saved() async => [
      for (final a in await AppointmentDao().getAll())
        (a.appointmentDate, a.startTime, a.status.dbValue)
    ];

Future<void> _open(WidgetTester tester, Widget form) => openScreen(
    tester,
    MaterialApp.router(
        routerConfig: GoRouter(initialLocation: '/form', routes: [
      GoRoute(
          path: '/',
          builder: (_, _) => const Text('Closed'),
          routes: [GoRoute(path: 'form', builder: (_, _) => form)]),
    ])));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settleApp(tester);
}

void main() {
  useTestDatabase();

  test('a repeat is one series, and only later pending ones are found', () async {
    final ids = await _bookWeekly(4);
    final dao = AppointmentDao();
    final second = (await dao.get(ids[1]))!;
    expect(second.seriesId, ids.first);
    expect(second.services.single.serviceNameSnapshot, 'Cut');
    await dao.cancelAll([ids[2]]);
    expect([for (final a in await dao.getLaterInSeries(second)) a.id], [ids[3]]);

    final single = (await dao.get(await dao.insert(_on(1))))!;
    expect(single.seriesId, isNull);
    expect(await dao.getLaterInSeries(single), isEmpty);
  });

  test('deleting several deletes none if one has a visit', () async {
    final ids = await _bookWeekly(2);
    final visit = await addBill();
    await AppointmentDao().updateStatus(ids[1], AppointmentStatus.completed, visitId: visit);
    await expectLater(AppointmentDao().deleteAll(ids), throwsA(isA<InUseException>()));
    expect(await _saved(), hasLength(2));
    await AppointmentDao().delete(ids[0]);
    expect(await _saved(), hasLength(1));
  });

  test('a series is in a backup, and an upgrade adds the column', () async {
    final ids = await _bookWeekly(2);
    final file = jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;
    await BackupService().importData(file);
    expect((await AppointmentDao().get(ids[1]))!.seriesId, ids.first);

    final db = await AppDatabase.instance.database;
    await db.execute('ALTER TABLE appointments DROP COLUMN series_id');
    await db.execute('PRAGMA user_version = 16');
    await AppDatabase.instance.close();
    expect((await AppointmentDao().get(ids[1]))!.seriesId, isNull);
  });

  test('a confirmation names every date and service', () {
    final a = _on(0).copyWith(appointmentDate: '2026-01-15', startTime: '14:30')
      ..customerName = 'Asha'
      ..services = [_cut, _cut.copyWith(serviceNameSnapshot: 'Facial')];
    final text = confirmationMessage(MessageTemplate.appointment.standardText,
        [a, a.copyWith(appointmentDate: '2026-01-22')], 'My Parlour');
    for (final part in ['Hi Asha', '15-Jan-2026, 22-Jan-2026', '2:30 PM', 'Cut, Facial', 'My Parlour']) {
      expect(text, contains(part));
    }
  });

  testWidgets('a new appointment is repeated and offers a confirmation', (tester) async {
    await tester.runAsync(addParlourData);
    await _open(
        tester,
        AppointmentFormScreen(
          preselectedCustomerId: 1,
          initialDate: DateUtils.addDaysToDate(_today, 1),
          initialTime: const TimeOfDay(hour: 10, minute: 0),
        ));
    Future<void> choose(String field, String option) async {
      await _tap(tester, find.text(field).last);
      await tester.tap(find.textContaining(option).last);
      await settleApp(tester);
    }

    await choose('Category *', 'Hair');
    await choose('Service', 'Cut');
    await _tap(tester, find.text('Add Service'));
    await choose('Does not repeat', 'Every 3 weeks');
    await choose('4', '3');
    await tester.tap(find.text('Save Appointment'));
    await settleApp(tester);

    expect(find.text('Send Confirmation?'), findsOneWidget);
    await tester.tap(find.text('Not Now'));
    await settleApp(tester);
    expect(find.text('Closed'), findsOneWidget);
    expect(await tester.runAsync(_saved),
        [for (final d in [1, 22, 43]) (_day(d), '10:00', 'PENDING')]);
  });

  for (final all in [true, false]) {
    testWidgets('moving a repeat booking changes ${all ? 'later ones too' : 'only that one'}',
        (tester) async {
      final ids = (await tester.runAsync(() => _bookWeekly(3)))!;
      await _open(tester, AppointmentFormScreen(appointmentId: ids[1]));
      // Two days later, through the date picker's typed entry.
      await _tap(tester, find.text('Appointment Date'));
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await settleApp(tester);
      final moved = DateUtils.addDaysToDate(_today, 10);
      await tester.enterText(
          find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)),
          '${moved.month}/${moved.day}/${moved.year}');
      await tester.tap(find.text('OK'));
      await settleApp(tester);
      await tester.tap(find.text('Save Appointment'));
      await settleApp(tester);
      await tester.tap(find.text(all ? 'This and Later Ones' : 'Only This One'));
      await settleApp(tester);
      await tester.tap(find.text('Not Now'));
      await settleApp(tester);
      expect(await tester.runAsync(_saved),
          [for (final d in [1, 10, all ? 17 : 15]) (_day(d), '10:00', 'PENDING')]);
    });
  }

  testWidgets('cancelling a repeat booking can include the later ones', (tester) async {
    final ids = (await tester.runAsync(() => _bookWeekly(3)))!;
    await openScreen(tester, AppointmentScreen(appointmentId: ids[1]));
    await tester.tap(find.byType(PopupMenuButton<String>));
    await settleApp(tester);
    await tester.tap(find.text('Cancel Appointment'));
    await settleApp(tester);
    await tester.tap(find.text('This and Later Ones'));
    await settleApp(tester);
    expect([for (final s in (await tester.runAsync(_saved))!) s.$3],
        ['PENDING', 'CANCELLED', 'CANCELLED']);
  });
}
