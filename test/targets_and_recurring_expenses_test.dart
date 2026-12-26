import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/recurring_expense.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/dashboard/due_expenses_card.dart';
import 'package:beauty_parlour/features/dashboard/sales_target_card.dart';
import 'package:beauty_parlour/features/expenses/recurring_expenses_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

RecurringExpense _rent(DateTime next,
        {ExpenseRepeat repeat = ExpenseRepeat.monthly, DateTime? start}) =>
    RecurringExpense(
        categoryId: 1,
        description: 'Shop rent',
        amount: 15000,
        repeat: repeat,
        startDate: start ?? next,
        nextDate: next);

Expense _expense(String date, {String description = 'Shop rent', double amount = 15000}) => Expense(
    expenseCategoryId: 1,
    expenseDate: date,
    description: description,
    amount: amount,
    paymentMethod: PaymentMethod.cash,
    createdDate: billDate);

/// Saves rent due on [next] with its category, and returns it.
Future<RecurringExpense> _addRent(DateTime next) async {
  await ExpenseDao().insertCategory(const ExpenseCategory(name: 'Rent'));
  await RecurringExpenseDao().save(_rent(next));
  return (await RecurringExpenseDao().getAll()).single;
}

void main() {
  useTestDatabase();

  test('the next date keeps to the chosen day', () {
    String next(RecurringExpense item) => isoDate(item.followingDate);
    expect(next(_rent(DateTime(2026, 1, 31))), '2026-02-28');
    expect(next(_rent(DateTime(2026, 2, 28), start: DateTime(2026, 1, 31))), '2026-03-31');
    expect(next(_rent(DateTime(2026, 12, 5))), '2027-01-05');
    expect(next(_rent(DateTime(2026, 12, 28), repeat: ExpenseRepeat.weekly)), '2027-01-04');
    expect(next(_rent(DateTime(2027, 2, 28), repeat: ExpenseRepeat.yearly, start: DateTime(2024, 2, 29))),
        '2028-02-29');
  });

  test('each due date can be added or skipped only once', () async {
    final january = await _addRent(DateTime(2026, 1, 5));
    final dao = RecurringExpenseDao();
    expect(await dao.getAll(dueBy: DateTime(2026, 1, 4)), isEmpty);
    expect(await dao.getAll(dueBy: DateTime(2026, 1, 5, 9)), hasLength(1));

    await dao.add(january, _expense('2026-01-06'));
    await expectLater(
        dao.add(january, _expense('2026-01-06')), throwsA(isA<RecurringExpenseException>()));
    await expectLater(dao.skip(january), throwsA(isA<RecurringExpenseException>()));
    expect(await ExpenseDao().getExpenses(), hasLength(1));

    final february = (await dao.getAll()).single;
    expect(isoDate(february.nextDate), '2026-02-05');
    await dao.skip(february);
    expect(isoDate((await dao.getAll()).single.nextDate), '2026-03-05');
    expect(await ExpenseDao().getExpenses(), hasLength(1));
  });

  test('a failure while adding leaves the date due', () async {
    final rent = await _addRent(DateTime(2026, 1, 5));
    await failOn('INSERT ON expenses');
    await expectLater(RecurringExpenseDao().add(rent, _expense('2026-01-05')), throwsException);
    expect(isoDate((await RecurringExpenseDao().getAll()).single.nextDate), '2026-01-05');
  });

  test('an expense entered by hand is noticed', () async {
    final rent = await _addRent(DateTime(2026, 2, 5));
    Future<String?> similar() async =>
        (await RecurringExpenseDao().findSimilar(rent))?.expenseDate;
    await ExpenseDao().insert(_expense('2026-01-05'));
    await ExpenseDao().insert(_expense('2026-02-05', description: 'Paint', amount: 90));
    expect(await similar(), isNull);
    await ExpenseDao().insert(_expense('2026-02-03', description: ' shop RENT ', amount: 14000));
    expect(await similar(), '2026-02-03');
  });

  test('recurring expenses are in a backup, and an upgrade adds the table', () async {
    await _addRent(DateTime(2026, 1, 5));
    final file = jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;
    await BackupService().importData(file);
    expect((await RecurringExpenseDao().getAll()).single.categoryName, 'Rent');

    final db = await AppDatabase.instance.database;
    await db.execute('DROP TABLE recurring_expenses');
    await db.execute('PRAGMA user_version = 19');
    await AppDatabase.instance.close();
    expect(await RecurringExpenseDao().getAll(), isEmpty);
    expect(await ExpenseDao().getCategories(), hasLength(1));
  });

  testWidgets('a due expense is asked about, and added once', (tester) async {
    final today = DateUtils.dateOnly(DateTime.now());
    await tester.runAsync(() async {
      await _addRent(today);
      await ExpenseDao().insert(_expense(isoDate(today)));
    });
    await openScreen(tester, const Scaffold(body: DueExpensesCard()));
    await tester.tap(find.text('Add'));
    await settleApp(tester);
    expect(find.textContaining('You already recorded "Shop rent"'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '14500.50');
    await tester.tap(find.text('Add Expense'));
    await settleApp(tester);
    final all = (await tester.runAsync(() => ExpenseDao().getExpenses()))!;
    expect([for (final e in all) e.amount], [14500.5, 15000]);
    expect(await tester.runAsync(() => RecurringExpenseDao().getAll(dueBy: today)), isEmpty);
  });

  testWidgets('a recurring expense is added from its screen', (tester) async {
    await tester.runAsync(() => ExpenseDao().insertCategory(const ExpenseCategory(name: 'Rent')));
    await openScreen(tester, const RecurringExpensesScreen());
    expect(find.text('No Recurring Expenses'), findsOneWidget);
    await tester.tap(find.text('Add'));
    await settleApp(tester);
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(find.text('Required'), findsNWidgets(2));
    await tester.enterText(find.widgetWithText(TextFormField, 'Description *'), 'Shop rent');
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount *'), '15000');
    await tester.tap(find.widgetWithText(DropdownButtonFormField<int>, 'Category *'));
    await settleApp(tester);
    await tester.tap(find.text('Rent').last);
    await settleApp(tester);
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(find.text('Shop rent'), findsOneWidget);
    expect(find.textContaining('Every month, next on'), findsOneWidget);
  });

  testWidgets('a target is set, and shows how far there is to go', (tester) async {
    await openScreen(
        tester, Scaffold(body: SalesTargetCard(sales: 40000, now: DateTime(2026, 12, 26))));
    await tester.tap(find.text('Set a Monthly Sales Target'));
    await settleApp(tester);
    await tester.enterText(find.byType(TextField), '100000');
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('₹60,000 to go: ₹10,000 a day for 6 days, with today'), findsOneWidget);

    await tester.tap(find.byTooltip('Change sales target'));
    await settleApp(tester);
    await tester.enterText(find.byType(TextField), '40000');
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(find.text('Target reached. Well done!'), findsOneWidget);
  });
}
