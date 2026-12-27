import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/appointments/appointments_screen.dart';
import 'package:beauty_parlour/features/customers/customers_list_screen.dart';
import 'package:beauty_parlour/features/dashboard/dashboard_screen.dart';
import 'package:beauty_parlour/features/dashboard/home_cards.dart';
import 'package:beauty_parlour/features/expenses/expense_form_screen.dart';
import 'package:beauty_parlour/features/reports/reports_home_screen.dart';
import 'package:beauty_parlour/shared/widgets/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

void main() {
  useTestDatabase();

  Finder cardOf(String title) =>
      find.ancestor(of: find.text(title).first, matching: find.byType(StatCard)).first;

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

  testWidgets('home shows today, what is owed, who to contact and the month', (tester) async {
    final now = DateTime.now();
    await tester.runAsync(() async {
      await addBill(date: now.toIso8601String(), paid: 400);
      await (await AppDatabase.instance.database)
          .update('payments', {'payment_date': now.toIso8601String()});
      // The leap year makes this work on 29 February too.
      await CustomerDao().insert(Customer(
          name: 'Bina', birthDate: '1992-${isoDate(now).substring(5)}', createdDate: billDate));
    });
    await openScreen(tester, const DashboardScreen());
    expect(find.descendant(of: cardOf('Collected'), matching: find.text('₹400')), findsOneWidget);
    expect(find.descendant(of: cardOf('Pending payments'), matching: find.text('₹600')),
        findsOneWidget);
    expect(find.text('1 bill'), findsOneWidget);
    expect(find.text('Greet'), findsOneWidget);
    expect(find.descendant(of: cardOf('Net sales'), matching: find.text('₹1,000')), findsOneWidget);
    expect(find.text('Top Services This Month'), findsOneWidget);
    expect(find.text('How Customers Paid This Month'), findsOneWidget);
    // In the order the parlour asked for.
    final tops = [
      for (final part in [
        'New Visit', 'Today', 'Last 5 Visits', "Today's appointments", 'Not Visited for a While', //
        'Came on This Date Last Month', 'Birthdays', 'This Month', 'Packages This Month',
      ])
        tester.getTopLeft(find.text(part).first).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('No appointments to come.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home says so when there is nothing yet', (tester) async {
    await openScreen(tester, const DashboardScreen());
    expect(find.text('Every bill is paid'), findsOneWidget);
    expect(find.text('No visits yet'), findsOneWidget);
    expect(find.text('Top Services This Month'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home lists the last 5 visits by date, newest first', (tester) async {
    await tester.runAsync(() async {
      // Not in the order of their dates, as when an old bill is added later.
      for (final (name, day) in [
        ('Chitra', 12), ('Asha', 10), ('Gita', 16), ('Bina', 11), ('Esha', 14), //
        ('Divya', 13), ('Farah', 15),
      ]) {
        final customer = await CustomerDao().insert(Customer(name: name, createdDate: billDate));
        final bill = await addBill(customerId: customer, date: '2026-01-${day}T10:00:00.000');
        if (name == 'Gita') await VisitDao().cancelVisit(bill, 'Mistake');
      }
    });
    await openScreen(tester, const DashboardScreen());
    final names = tester
        .widgetList<AppRow>(
            find.descendant(of: find.byType(RecentVisits), matching: find.byType(AppRow)))
        .map((row) => row.title);
    expect(names, ['Farah', 'Esha', 'Divya', 'Chitra', 'Bina']);
    expect(find.text('15-Jan-2026\nCut'), findsOneWidget);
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
    expect(find.text('Last 5 Visits'), findsOneWidget);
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
