import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/appointments/appointments_screen.dart';
import 'package:beauty_parlour/features/customers/customers_list_screen.dart';
import 'package:beauty_parlour/features/dashboard/dashboard_screen.dart';
import 'package:beauty_parlour/features/expenses/expense_form_screen.dart';
import 'package:beauty_parlour/features/reports/reports_home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

void main() {
  useTestDatabase();

  Finder rowOf(String title) => find.ancestor(of: find.text(title), matching: find.byType(Row)).first;

  Future<int> book(int customer, DateTime day, String time) => AppointmentDao().insert(Appointment(
      customerId: customer,
      serviceNameSnapshot: 'Facial',
      appointmentDate: isoDate(day),
      startTime: time,
      createdDate: billDate));

  test('bills of any date count as pending, except paid and cancelled ones', () async {
    await addBill(date: '2020-01-01T10:00:00', paid: 400);
    await addBill(paid: 0);
    await addBill(paid: 1000);
    final cancelled = await addBill(paid: 0);
    await VisitDao().cancelVisit(cancelled, 'Mistake');
    final (bills, total) = await VisitDao().getPendingTotal();
    final listed = await VisitDao().getPendingVisits();
    expect((bills, total), (2, 1600));
    expect((bills, total), (listed.length, listed.fold(0.0, (sum, v) => sum + v.pendingAmount)));
  });

  testWidgets('home shows what was collected, what is owed and who to contact', (tester) async {
    final now = DateTime.now();
    await tester.runAsync(() async {
      await addBill(date: now.toIso8601String(), paid: 400);
      // The leap year makes this work on 29 February too.
      await CustomerDao().insert(Customer(
          name: 'Bina', birthDate: '1992-${isoDate(now).substring(5)}', createdDate: billDate));
    });
    await openScreen(tester, const DashboardScreen());
    expect(find.text('Collected today'), findsOneWidget);
    expect(find.descendant(of: rowOf('Pending payments'), matching: find.text('₹600')),
        findsOneWidget);
    expect(find.text('1 bill'), findsOneWidget);
    expect(find.text('1 birthday'), findsOneWidget);
    expect(find.text('No appointments to come.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home says so when nothing needs attention', (tester) async {
    await openScreen(tester, const DashboardScreen());
    expect(find.text('Every bill is paid'), findsOneWidget);
    expect(find.text('No one right now'), findsOneWidget);
  });

  testWidgets("today's appointments are listed even when their time has passed", (tester) async {
    final now = DateTime.now();
    final tomorrow = DateUtils.addDaysToDate(now, 1);
    late int early;
    await tester.runAsync(() async {
      await addParlourData();
      early = await book(1, now, '00:00');
      await book(2, tomorrow, '10:00');
    });
    await openScreen(tester, const DashboardScreen());
    expect(find.text("Today's appointments"), findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Bina'), findsNothing);

    await tester.runAsync(() => AppointmentDao().updateStatus(early, AppointmentStatus.notAttended));
    await tester.pumpWidget(const SizedBox());
    await openScreen(tester, const DashboardScreen());
    expect(find.text('Next appointments'), findsOneWidget);
    expect(find.text('Bina'), findsOneWidget);
    expect(find.text('10:00, Facial'), findsOneWidget);
  });

  testWidgets('home can be loaded again after a failure', (tester) async {
    await tester.runAsync(() async =>
        (await AppDatabase.instance.database).execute('ALTER TABLE payments RENAME TO gone'));
    await openScreen(tester, const DashboardScreen());
    expect(find.text('Could Not Load'), findsOneWidget);
    await tester.runAsync(() async =>
        (await AppDatabase.instance.database).execute('ALTER TABLE gone RENAME TO payments'));
    await tester.tap(find.text('Retry'));
    await settleApp(tester);
    expect(find.text('Collected today'), findsOneWidget);
  });

  testWidgets('the bottom bar and Back move between the main screens', (tester) async {
    final settings = SettingsProvider();
    await tester.runAsync(() async {
      await SettingsDao().setSetting('parlour_name', 'Glow');
      await settings.loadSettings();
    });
    final exits = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'SystemNavigator.pop') exits.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await openWholeApp(tester, settings);
    Future<void> tap(String text) async {
      await tester.tap(find.text(text).last);
      await settleApp(tester);
    }

    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await settleApp(tester);
    }

    await tap('Bookings');
    expect(find.byType(AppointmentsScreen), findsOneWidget);
    await tap('Customers');
    expect(find.byType(CustomersListScreen), findsOneWidget);
    await back();
    expect(find.byType(DashboardScreen), findsOneWidget);

    await tap('More');
    await tap('Reports');
    expect(find.byType(ReportsHomeScreen), findsOneWidget);
    expect(find.text('Bookings'), findsOneWidget, reason: 'the bottom bar stays');
    await back();
    expect(find.byType(DashboardScreen), findsOneWidget);

    await tap('More');
    await tap('Add Expense');
    expect(find.byType(ExpenseFormScreen), findsOneWidget);
    await back();
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(exits, isEmpty);
    await back();
    expect(exits, hasLength(1));
  });
}
