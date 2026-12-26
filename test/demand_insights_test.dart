import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/lost_customer.dart';
import 'package:beauty_parlour/core/models/reminder_models.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/reminders/lost_customers_screen.dart';
import 'package:beauty_parlour/features/reports/busy_times_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

String _daysAgo(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - days, 11).toIso8601String();
}

/// Adds a customer who visited the given numbers of days ago.
Future<int> _customer(String name, List<int> daysAgo) async {
  final id = await CustomerDao().insert(Customer(name: name, createdDate: billDate));
  for (final days in daysAgo) {
    await addBill(customerId: id, paid: 1000, date: _daysAgo(days));
  }
  return id;
}

Future<void> _book(int customer, String date, String time,
        {AppointmentStatus status = AppointmentStatus.pending}) =>
    AppointmentDao().insert(Appointment(
        customerId: customer,
        serviceNameSnapshot: 'Cut',
        appointmentDate: date,
        startTime: time,
        status: status,
        createdDate: billDate));

void main() {
  useTestDatabase();

  test('visits count by weekday, and hours come from appointments', () async {
    final id = await addBillCustomer();
    await addBill(customerId: id, date: '2026-01-15T22:00:00.000'); // Thursday
    await addBill(customerId: id, date: '2026-01-22T10:00:00.000'); // Thursday
    await addBill(customerId: id, date: '2026-01-18T10:00:00.000'); // Sunday
    final cancelled = await addBill(customerId: id, date: '2026-01-19T10:00:00.000');
    await VisitDao().cancelVisit(cancelled, 'Test');
    await addBill(customerId: id, date: '2026-02-01T00:00:00.000');
    await _book(id, '2026-01-15', '15:30');
    await _book(id, '2026-01-16', '15:00', status: AppointmentStatus.notAttended);
    await _book(id, '2026-01-16', '09:15');
    await _book(id, '2026-01-16', '11:00', status: AppointmentStatus.cancelled);
    await _book(id, '2026-02-01', '09:00');

    final january = DateRange.custom(DateTime(2026), DateTime(2026, 1, 31));
    final start = january.start.toIso8601String();
    final end = january.endExclusive.toIso8601String();
    expect(await ReportDao().getVisitsByWeekday(start, end), {4: 2, 7: 1});
    expect(await ReportDao().getAppointmentsByHour(start, end), {9: 1, 15: 2});
    // January 2026 starts on a Thursday and ends on a Saturday.
    expect([for (var d = 1; d <= 7; d++) january.countWeekday(d)], [4, 4, 4, 5, 5, 5, 4]);
    expect(DateRange.custom(DateTime(2026), DateTime(2026)).countWeekday(5), 0);
  });

  test('a usual gap needs enough visits and a steady pattern', () {
    int? usual(List<int> days) =>
        LostCustomer.usualGapOf([for (final d in days) DateTime(2026, 1, 1 + d, d % 5)]);
    expect(usual([0, 30, 60, 90]), 30);
    expect(usual([0, 30, 60]), isNull);
    // Two bills on one day are one visit.
    expect(usual([0, 0, 30, 60]), isNull);
    // A touch-up soon after a visit doesn't break the pattern.
    expect(usual([0, 2, 32, 62, 65, 95]), 30);
    expect(usual([0, 5, 65, 72, 162]), isNull);
  });

  test('only regular customers who stopped coming are lost', () async {
    await _customer('Monthly, away long', [170, 140, 110, 80]);
    await _customer('Weekly, away longest', [121, 114, 107, 100]);
    await _customer('Monthly, not late yet', [140, 110, 80, 50]);
    await _customer('Weekly, on holiday', [46, 39, 32, 25]);
    await _customer('No pattern', [400, 395, 335, 328, 238]);
    await _customer('Too few visits', [160, 130, 100]);
    final booked = await _customer('Has a booking', [170, 140, 110, 80]);
    await _book(booked, _daysAgo(-2).substring(0, 10), '10:00');
    final inactive = await _customer('Inactive', [170, 140, 110, 80]);
    final db = await AppDatabase.instance.database;
    await db.update('customers', {'is_active': 0}, where: 'id = ?', whereArgs: [inactive]);

    final lost = await ReminderDao().findLostRegulars();
    expect([for (final c in lost) (c.name, c.usualGap, c.visitDays)], [
      ('Monthly, away long', 30, 4),
      ('Weekly, away longest', 7, 4),
    ]);
  });

  testWidgets('a lost customer can be sent a message, which is recorded', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'), (_) async => 'com.whatsapp');
    final id = await tester.runAsync(() => _customer('Asha', [170, 140, 110, 80]));
    await openScreen(tester, const LostCustomersScreen());
    expect(find.textContaining('Usually every 30 days, 4 visits'), findsOneWidget);
    await tester.tap(find.text('Send'));
    await settleApp(tester);
    expect(find.textContaining('We miss you!'), findsOneWidget);
    await tester.tap(find.textContaining('WhatsApp').last);
    await settleApp(tester);
    expect(find.text('Send Again'), findsOneWidget);
    final sent = await tester.runAsync(() => ReminderDao().getForCustomer(id!));
    expect(sent!.single.type, ReminderType.comeBack);
  });

  testWidgets('the busiest day and hour are shown', (tester) async {
    await openScreen(
        tester,
        Scaffold(
            body: BusyTimesTab(
          visitsByWeekday: const {6: 9, 1: 3},
          bookingsByHour: const {10: 1, 13: 4},
          range: DateRange.custom(DateTime(2026), DateTime(2026, 1, 31)),
        )));
    expect(find.text('9  avg 1.8', findRichText: true), findsOneWidget);
    expect(find.text('0  avg 0.0', findRichText: true), findsNWidgets(5));
    expect(find.text('12 PM'), findsOneWidget);
    expect(find.text('2 PM'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
