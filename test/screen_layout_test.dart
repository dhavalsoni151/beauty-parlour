import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/reports/sales_trend_chart.dart';
import 'package:beauty_parlour/features/services/service_types_screen.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

Future<void> _open(WidgetTester tester, String path) async {
  final settings = SettingsProvider();
  await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow'));
  await tester.runAsync(settings.loadSettings);
  await openWholeApp(tester, settings);
  // The router outlives a test, so go back to Home first.
  final router = GoRouter.of(tester.element(find.byType(Scaffold).first))..go('/');
  await settleApp(tester);
  router.push(path).ignore();
  await settleApp(tester);
}

void main() {
  useTestDatabase();

  testWidgets('the list shows a balance, and the profile asks which bill is paid', (tester) async {
    final asha = (await tester.runAsync(() async {
      final id = await addBillCustomer();
      await addBill(customerId: id, total: 700);
      await addBill(customerId: id, total: 500, paid: 200, date: '2026-02-10T10:00:00.000');
      return id;
    }))!;
    await _open(tester, '/customers');
    expect(find.text('Last visit 10-Feb-2026'), findsOneWidget);
    expect(find.text('₹1,000'), findsOneWidget);

    await tester.tap(find.text('Asha'));
    await settleApp(tester);
    await tester.tap(find.text('Receive'));
    await settleApp(tester);
    expect(find.text('Which bill is being paid?'), findsOneWidget);
    await tester.tap(find.textContaining('15-Jan-2026').last);
    await settleApp(tester);
    await tester.tap(find.text('Confirm'));
    await settleApp(tester);

    final bills = await tester.runAsync(() => VisitDao().getVisits(customerId: asha));
    expect({for (final b in bills!) b.finalTotal: b.pendingAmount}, {700.0: 0.0, 500.0: 300.0});
    expect(find.text('₹300'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('skipping a reminder goes on to the next customer', (tester) async {
    await tester.runAsync(() async {
      for (final name in ['Asha', 'Bina']) {
        await addBill(
            customerId: await CustomerDao().insert(Customer(name: name, createdDate: billDate)));
      }
    });
    await _open(tester, '/reminders');
    await tester.tap(find.text('Select All'));
    await settleApp(tester);
    await tester.tap(find.text('Send Reminders'));
    await settleApp(tester);
    expect(find.text('Message for Asha'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await settleApp(tester);
    expect(find.text('Message for Asha'), findsNothing);
    expect(find.text('Message for Bina'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await settleApp(tester);
    expect(find.text('Message for Bina'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a category lists its services under their types', (tester) async {
    late int skin;
    await tester.runAsync(() async {
      skin = await CategoryDao().insert(Category(name: 'Skin', createdDate: billDate));
      Future<int> type(String name) => ServiceTypeDao()
          .insert(ServiceType(categoryId: skin, name: name, createdDate: billDate));
      final wax = await type('Wax');
      await type('Peels');
      for (final (name, typeId) in [('Facial', null), ('Full Arms', wax)]) {
        await ServiceDao().insert(Service(
            categoryId: skin,
            serviceTypeId: typeId,
            name: name,
            defaultPrice: 300,
            createdDate: billDate));
      }
    });
    await openScreen(tester, ServiceTypesScreen(categoryId: skin));
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    final shown = ['Facial', 'Peels', 'Wax']..sort((a, b) => top(a).compareTo(top(b)));
    expect(shown.first, 'Facial', reason: 'services without a type come first');
    expect(top('Full Arms'), greaterThan(top('Wax')));
    expect(find.text('Add a Service Here'), findsOneWidget, reason: 'Peels is empty');
  });

  testWidgets('editing an expense keeps its paise', (tester) async {
    await tester.runAsync(() async {
      final rent = await ExpenseDao().insertCategory(const ExpenseCategory(name: 'Bills'));
      await ExpenseDao().insert(Expense(
          expenseCategoryId: rent,
          expenseDate: isoDate(DateTime.now()),
          description: 'Electricity',
          amount: 1450.5,
          paymentMethod: PaymentMethod.cash,
          createdDate: billDate));
    });
    await _open(tester, '/expenses');
    await tester.tap(find.text('Electricity'));
    await settleApp(tester);
    expect(find.widgetWithText(TextFormField, '1450.50'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Electricity'), 'Power');
    await tester.tap(find.text('Save Changes'));
    await settleApp(tester);
    final saved = (await tester.runAsync(() => ExpenseDao().getExpenses()))!.single;
    expect([saved.description, saved.amount], ['Power', 1450.5]);
  });

  group('the sales chart', () {
    Future<List<double>> bars(WidgetTester tester, DateTime start, DateTime end) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SalesTrendChart(
            data: const [
              {'date': '2026-03-02', 'sales': 500.0},
              {'date': '2026-03-04', 'sales': 1200.0},
            ],
            range: DateRange.custom(start, end),
          ),
        ),
      ));
      final chart = tester.widget<BarChart>(find.byType(BarChart)).data;
      return [for (final g in chart.barGroups) g.barRods.single.toY];
    }

    testWidgets('has a bar for every day, and gives a tapped one', (tester) async {
      expect(await bars(tester, DateTime(2026, 3), DateTime(2026, 3, 5)), [0, 500, 0, 1200, 0]);
      expect(find.text('Best day: 04 Mar, ₹1,200'), findsOneWidget);
      final chart = tester.getRect(find.byType(BarChart));
      await tester.tapAt(Offset(chart.left + chart.width / 4, chart.center.dy));
      await tester.pumpAndSettle();
      expect(find.text('02 Mar, ₹500'), findsOneWidget);
    });

    testWidgets('adds long periods up by month', (tester) async {
      expect(await bars(tester, DateTime(2026), DateTime(2026, 4, 30)), [0, 0, 1700, 0]);
      expect(find.text('Sales by Month'), findsOneWidget);
    });
  });
}
