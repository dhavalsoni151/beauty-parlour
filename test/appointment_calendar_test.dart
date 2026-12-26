import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/appointments/appointment_calendar.dart';
import 'package:beauty_parlour/features/appointments/appointment_form_screen.dart';
import 'package:beauty_parlour/features/appointments/appointments_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

Appointment _at(String start, [String? end, String date = '2026-01-14']) => Appointment(
    customerId: 1,
    serviceNameSnapshot: 'Cut',
    appointmentDate: date,
    startTime: start,
    endTime: end,
    createdDate: billDate);

Future<void> _setCutMinutes(int minutes) async {
  final cut = (await ServiceDao().getServices()).firstWhere((s) => s.name == 'Cut');
  await ServiceDao().update(cut.copyWith(durationMinutes: minutes));
}

/// Books Cut for Asha, the first customer and service added.
Future<int> _book(Appointment a) async {
  final cut = (await ServiceDao().getServices()).firstWhere((s) => s.name == 'Cut');
  return AppointmentDao().insert(a.copyWith(categoryId: cut.categoryId), services: [
    AppointmentService(
        appointmentId: 0,
        serviceId: cut.id,
        categoryId: cut.categoryId,
        categoryNameSnapshot: 'Hair',
        serviceNameSnapshot: 'Cut',
        price: 200,
        quantity: 2,
        total: 400),
  ]);
}

void main() {
  useTestDatabase();

  test('appointments overlap when they share some time on the same day', () {
    final ten = _at('10:00', '11:00');
    expect(ten.overlaps(_at('10:30', '10:45')), isTrue);
    expect(ten.overlaps(_at('09:30', '10:01')), isTrue);
    expect(ten.overlaps(_at('11:00', '12:00')), isFalse);
    expect(ten.overlaps(_at('09:00', '10:00')), isFalse);
    expect(ten.overlaps(_at('10:00', '11:00', '2026-01-15')), isFalse);
    // Without an end time it counts as 30 minutes.
    expect(ten.overlaps(_at('09:31')), isTrue);
    expect(ten.overlaps(_at('09:30')), isFalse);
    expect(Appointment.timeOf(23 * 60 + 120), '23:59');
  });

  test('overlapping appointments are placed side by side', () {
    final a = _at('10:00', '12:00'), b = _at('10:30', '11:00');
    final c = _at('11:00', '11:30'), d = _at('12:00', '13:00');
    expect(placeAppointments([d, c, b, a]), {a: (0, 2), b: (1, 2), c: (1, 2), d: (0, 1)});
  });

  test('only other pending appointments count as overlapping', () async {
    await addParlourData();
    final id = await _book(_at('10:00', '11:00'));
    final dao = AppointmentDao();
    expect(await dao.getOverlapping([_at('10:30')]), hasLength(1));
    expect(await dao.getOverlapping([(await dao.get(id))!]), isEmpty);
    await dao.updateStatus(id, AppointmentStatus.cancelled);
    expect(await dao.getOverlapping([_at('10:30')]), isEmpty);
  });

  test('durations are in a backup, and an upgrade adds them', () async {
    await addParlourData();
    await _setCutMinutes(45);
    final file = jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;
    await BackupService().importData(file);
    expect((await ServiceDao().getDurations()).values, [45]);

    final db = await AppDatabase.instance.database;
    await db.execute('ALTER TABLE services DROP COLUMN duration_minutes');
    await db.execute('PRAGMA user_version = 15');
    await db.execute('ALTER TABLE appointments DROP COLUMN series_id');
    await AppDatabase.instance.close();
    expect(await ServiceDao().getDurations(), isEmpty);
    await _setCutMinutes(30);
    expect((await ServiceDao().getDurations()).values, [30]);
  });

  testWidgets('the end time is worked out, and an overlap asks first', (tester) async {
    late int id;
    await tester.runAsync(() async {
      await addParlourData();
      await _setCutMinutes(45);
      id = await _book(_at('10:00'));
      await _book(_at('11:15', '12:00'));
    });
    await openScreen(
        tester,
        MaterialApp.router(
            routerConfig: GoRouter(initialLocation: '/form', routes: [
          GoRoute(path: '/', builder: (_, _) => const Text('Closed'), routes: [
            GoRoute(path: 'form', builder: (_, _) => AppointmentFormScreen(appointmentId: id)),
          ]),
        ])));
    await tester.scrollUntilVisible(find.text('Ends at 11:30 (90 minutes)'), 200,
        scrollable: find.byType(Scrollable).first);

    await tester.tap(find.text('Save Appointment'));
    await settleApp(tester);
    expect(find.textContaining('14 Jan, 11:15 - 12:00 Asha (Cut)'), findsOneWidget);
    await tester.tap(find.text('Go Back'));
    await settleApp(tester);
    expect((await tester.runAsync(() => AppointmentDao().get(id)))!.endTime, isNull);

    await tester.tap(find.text('Save Appointment'));
    await settleApp(tester);
    await tester.tap(find.text('Book Anyway'));
    await settleApp(tester);
    expect(find.text('Closed'), findsOneWidget);
    expect((await tester.runAsync(() => AppointmentDao().get(id)))!.endTime, '11:30');
  });

  testWidgets('the day and week views open a booking and book a free time', (tester) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final date = isoDate(today);
    await tester.runAsync(() async {
      await addParlourData();
      await _book(_at('10:00', '11:00', date));
    });
    await openScreen(
        tester,
        MaterialApp.router(
            routerConfig: GoRouter(routes: [
          GoRoute(path: '/', builder: (_, _) => const AppointmentsScreen()),
          GoRoute(
              path: '/appointment/new',
              builder: (_, s) => Scaffold(appBar: AppBar(), body: Text('New ${s.uri.query}'))),
          GoRoute(
              path: '/appointment/:id',
              builder: (_, s) =>
                  Scaffold(appBar: AppBar(), body: Text('Open ${s.pathParameters['id']}'))),
        ])));

    for (final view in ['Day', 'Week']) {
      await tester.tap(find.text(view));
      await settleApp(tester);
      await tester.tap(find.textContaining('Asha'));
      await settleApp(tester);
      expect(find.text('Open 1'), findsOneWidget);
      await tester.pageBack();
      await settleApp(tester);

      // 09:30 is an hour and a half below the first hour shown, 08:00.
      final day = tester.getRect(find.byKey(ValueKey(date)));
      await tester.tapAt(Offset(
          day.left + 20, day.top + 1.6 * AppointmentCalendar.hourHeight));
      await settleApp(tester);
      expect(find.text('New date=$date&time=${9 * 60 + 30}'), findsOneWidget);
      await tester.pageBack();
      await settleApp(tester);
    }

    // The week moves by seven days.
    await tester.tap(find.byTooltip('Next'));
    await settleApp(tester);
    expect(find.byKey(ValueKey(isoDate(DateUtils.addDaysToDate(today, 7)))), findsOneWidget);
    expect(find.textContaining('Asha'), findsNothing);
  });

  testWidgets('the week view starts at the chosen day, also after the day view', (tester) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final week = [for (var d = 12; d <= 18; d++) DateTime(2026, 1, d)];
    Future<void> show(List<DateTime> days) async {
      await tester.pumpWidget(MaterialApp(
          home: SingleChildScrollView(
              child: AppointmentCalendar(
                  days: days,
                  focusDay: week.last,
                  appointments: const [],
                  onOpen: (_) {},
                  onBook: (_, _) {}))));
      await tester.pumpAndSettle();
    }

    void expectSundayShown() => expect(
        tester.getRect(find.byKey(const ValueKey('2026-01-18'))).right, lessThanOrEqualTo(360));

    await show(week);
    expectSundayShown();
    await show([week.last]);
    await show(week);
    expectSundayShown();
  });
}
