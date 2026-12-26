import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/waiting_entry.dart';
import 'package:beauty_parlour/features/appointments/appointment_calendar.dart';
import 'package:beauty_parlour/features/appointments/appointment_form_screen.dart';
import 'package:beauty_parlour/features/appointments/appointments_screen.dart';
import 'package:beauty_parlour/features/appointments/waiting_list_screen.dart';
import 'package:beauty_parlour/features/customers/customer_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

final _today = DateUtils.dateOnly(DateTime.now());
String _day(int daysAhead) => isoDate(DateUtils.addDaysToDate(_today, daysAhead));

/// Asha is customer 1 and Bina customer 2.
Appointment _appointment({int customer = 1, String? date, String start = '15:00'}) => Appointment(
    customerId: customer,
    categoryId: 1,
    serviceNameSnapshot: 'Cut',
    appointmentDate: date ?? _day(3),
    startTime: start,
    createdDate: billDate);

WaitingEntry _waiting({int customer = 2, int from = 1, int to = 5}) => WaitingEntry(
    customerId: customer,
    fromDate: _day(from),
    toDate: _day(to),
    notes: 'Mornings',
    createdDate: billDate,
    services: const {1: 'Cut', 2: 'Colour'});

Future<void> _open(WidgetTester tester, String location) => openScreen(
    tester,
    MaterialApp.router(
        routerConfig: GoRouter(initialLocation: location, routes: [
      GoRoute(path: '/', builder: (_, _) => const SizedBox()),
      GoRoute(path: '/waiting-list', builder: (_, _) => const WaitingListScreen()),
      GoRoute(
          path: '/customer/:id',
          builder: (_, s) =>
              CustomerProfileScreen(customerId: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/appointment/new',
          builder: (_, s) => AppointmentFormScreen(
              waitingId: int.parse(s.uri.queryParameters['waitingId']!),
              initialDate: DateTime.parse(s.uri.queryParameters['date']!),
              initialTime: TimeOfDay(
                  hour: int.parse(s.uri.queryParameters['time'] ?? '600') ~/ 60, minute: 0))),
      GoRoute(
          path: '/appointment/:id',
          builder: (_, s) =>
              AppointmentScreen(appointmentId: int.parse(s.pathParameters['id']!))),
    ])));

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settleApp(tester);
}

void main() {
  useTestDatabase();

  test('a freed time is matched on the wanted dates, but not to who gave it up', () {
    final entry = _waiting();
    expect(entry.match([_appointment(date: _day(0)), _appointment(date: _day(5))])!.appointmentDate,
        _day(5));
    expect(entry.match([_appointment(date: _day(6))]), isNull);
    expect(entry.match([_appointment(customer: 2)]), isNull);
  });

  test('entries are saved, changed, backed up and removed', () async {
    await addParlourData();
    final dao = WaitingListDao();
    await dao.save(_waiting());
    final saved = (await dao.getAll()).single;
    expect([saved.customerName, saved.serviceNames, saved.notes], ['Bina', 'Cut, Colour', 'Mornings']);

    await dao.save(WaitingEntry(
        id: saved.id,
        customerId: 2,
        fromDate: _day(1),
        toDate: _day(1),
        createdDate: billDate,
        services: const {2: 'Colour'}));
    final file = jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;
    await dao.delete(saved.id!);
    expect(await dao.getAll(), isEmpty);
    await BackupService().importData(file);
    final restored = (await dao.getAll()).single;
    expect([restored.toDate, restored.serviceNames], [_day(1), 'Colour']);

    // A backup from before the waiting list has neither table.
    await BackupService().importData({...file, 'schemaVersion': 17}
      ..remove('waiting_list')
      ..remove('waiting_list_services'));
    expect(await dao.getAll(), isEmpty);
  });

  test('an upgrade from version 17 adds the waiting list', () async {
    await addParlourData();
    final db = await AppDatabase.instance.database;
    await db.execute('DROP TABLE waiting_list_services');
    await db.execute('DROP TABLE waiting_list');
    await db.execute('PRAGMA user_version = 17');
    await AppDatabase.instance.close();
    await WaitingListDao().save(_waiting());
    expect(await WaitingListDao().getAll(), hasLength(1));
  });

  testWidgets('cancelling offers the time, and booking it removes the entry', (tester) async {
    await tester.runAsync(() async {
      await addParlourData();
      await AppointmentDao().insert(_appointment());
      await WaitingListDao().save(_waiting());
    });
    await _open(tester, '/appointment/1');
    await tester.tap(find.byType(PopupMenuButton<String>));
    await settleApp(tester);
    await _tap(tester, 'Cancel Appointment');
    await _tap(tester, 'Cancel Appointment');
    expect(find.text('Someone Is Waiting'), findsOneWidget);
    await _tap(tester, 'Bina');
    await _tap(tester, 'Save Appointment');
    await _tap(tester, 'Not Now');

    await tester.runAsync(() async {
      final booked = (await AppointmentDao().getAll(customerId: 2)).single;
      expect([booked.appointmentDate, booked.startTime, booked.notes], [_day(3), '15:00', 'Mornings']);
      expect([for (final s in booked.services) s.serviceNameSnapshot], ['Cut', 'Colour']);
      expect(await WaitingListDao().getAll(), isEmpty);
    });
  });

  testWidgets('nothing is offered when nobody is waiting for that day', (tester) async {
    await tester.runAsync(() async {
      await addParlourData();
      await AppointmentDao().insert(_appointment());
      await WaitingListDao().save(_waiting(from: 4));
    });
    await _open(tester, '/appointment/1');
    await tester.tap(find.byType(PopupMenuButton<String>));
    await settleApp(tester);
    await _tap(tester, 'Cancel Appointment');
    await _tap(tester, 'Cancel Appointment');
    expect(find.text('Someone Is Waiting'), findsNothing);
    expect(find.text('CANCELLED'), findsOneWidget);
  });

  testWidgets('a customer is added to the list from the screen', (tester) async {
    await tester.runAsync(addParlourData);
    await _open(tester, '/waiting-list');
    expect(find.text('Nobody Is Waiting'), findsOneWidget);
    await _tap(tester, 'Add Customer');
    await _tap(tester, 'Save');
    expect(find.text('Please choose a customer.'), findsOneWidget);
    await _tap(tester, 'Customer');
    await _tap(tester, 'Asha');
    await _tap(tester, 'Facial');
    await _tap(tester, 'Preferred Dates');
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await settleApp(tester);
    final fields = find.descendant(
        of: find.byType(DateRangePickerDialog), matching: find.byType(TextField));
    for (final (i, ahead) in [1, 5].indexed) {
      final d = DateUtils.addDaysToDate(_today, ahead);
      await tester.enterText(fields.at(i), '${d.month}/${d.day}/${d.year}');
    }
    await _tap(tester, 'OK');
    await _tap(tester, 'Save');
    final saved = (await tester.runAsync(WaitingListDao().getAll))!.single;
    expect([saved.customerName, saved.serviceNames, saved.fromDate, saved.toDate],
        ['Asha', 'Facial', _day(1), _day(5)]);
    expect(find.text('Asha'), findsOneWidget);
  });

  testWidgets('missed appointments show on the profile and when booking', (tester) async {
    await tester.runAsync(() async {
      await addParlourData();
      final dao = AppointmentDao();
      for (final start in ['10:00', '12:00']) {
        await dao.updateStatus(await dao.insert(_appointment(customer: 2, start: start)),
            AppointmentStatus.notAttended);
      }
      expect(await dao.getMissedCounts(), {2: 2});
      await WaitingListDao().save(_waiting());
    });
    await _open(tester, '/customer/2');
    expect(find.text('Missed 2 appointments'), findsOneWidget);
    await _open(tester, '/appointment/new?waitingId=1&date=${_day(1)}');
    expect(find.text('Bina has missed 2 appointments.'), findsOneWidget);
  });
}
