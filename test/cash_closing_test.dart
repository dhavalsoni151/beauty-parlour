import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/cash_closing.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/features/cash_closing/cash_closing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

const _day = '2026-01-15'; // the day of billDate
final _dao = CashClosingDao();

Future<int> _spend(double amount, {PaymentMethod method = PaymentMethod.cash, String date = billDate}) async {
  final category =
      await ExpenseDao().insertCategory(const ExpenseCategory(name: 'Supplies'));
  return ExpenseDao().insert(Expense(
      expenseCategoryId: category,
      expenseDate: date,
      description: 'Cotton',
      amount: amount,
      paymentMethod: method,
      createdDate: billDate));
}

Future<void> _close(String date, double counted, {double opening = 0, String note = ''}) async {
  final day = await _dao.getDay(date);
  await _dao.save(CashClosing(
      date: date,
      openingCash: opening,
      cashReceived: day.cashReceived,
      cashSpent: day.cashSpent,
      countedCash: counted,
      note: note));
}

void main() {
  useTestDatabase();

  test('only cash of that day that was not cancelled counts', () async {
    await addBill(paid: 600);
    final cancelledBill = await addBill(paid: 300);
    await VisitDao().cancelVisit(cancelledBill, 'Mistake');
    final corrected = await addBill(paid: 200);
    await PaymentDao().correct(
        (await PaymentDao().getForVisit(corrected)).single.id!, 'Was UPI', 200, PaymentMethod.upi);
    await PaymentDao().receive(await addBill(), 500, PaymentMethod.cash); // today
    await _spend(150);
    await _spend(70, method: PaymentMethod.upi);
    await _spend(90, date: '2026-01-16');

    final day = await _dao.getDay(_day);
    expect([day.cashReceived, day.cashSpent], [600, 150]);
    expect(CashClosing.expected(1000, day.cashReceived, day.cashSpent), 1450);
  });

  test('a day starts with the cash counted at the closing before it', () async {
    await _close('2026-01-10', 700);
    await _close('2026-01-14', 900);
    await _close('2026-01-16', 100);
    expect((await _dao.getDay(_day)).previous!.countedCash, 900);
    expect((await _dao.getDay('2026-01-01')).previous, isNull);
  });

  test('a change after closing is noticed until the day is closed again', () async {
    await addBill(paid: 600);
    await _close(_day, 600);
    expect((await _dao.getHistory()).single.changedSinceClosing, isFalse);

    final expense = await _spend(100);
    expect((await _dao.getHistory()).single.changedSinceClosing, isTrue);
    await ExpenseDao().delete(expense);
    expect((await _dao.getDay(_day)).changedSinceClosing, isFalse);

    await _spend(100);
    await _close(_day, 500);
    final closed = (await _dao.getHistory()).single;
    expect([closed.changedSinceClosing, closed.closing!.difference], [false, 0]);
  });

  test('closings are in a backup, and older backups have none', () async {
    await addBill(paid: 600);
    await _close(_day, 550, note: 'Tea');
    final file = jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;
    await _close(_day, 1);
    await BackupService().importData(file);
    final closing = (await _dao.getHistory()).single.closing!;
    expect([closing.countedCash, closing.difference, closing.note], [550, -50, 'Tea']);

    await BackupService().importData({...file, 'schemaVersion': 13}..remove('cash_closings'));
    expect(await _dao.getHistory(), isEmpty);
  });

  test('an upgrade from version 13 adds the table', () async {
    final db = await AppDatabase.instance.database;
    await db.execute('DROP TABLE cash_closings');
    await db.execute('PRAGMA user_version = 13');
    await AppDatabase.instance.close();
    await _close(_day, 0);
    expect(await _dao.getHistory(), hasLength(1));
  });

  testWidgets('closing today needs a reason only when the cash differs', (tester) async {
    await tester.runAsync(() async {
      await PaymentDao().receive(await addBill(), 500, PaymentMethod.cash);
      await _close(_day, 1000);
    });
    await openScreen(tester, const CashClosingScreen());
    expect(find.widgetWithText(TextFormField, '1000'), findsOneWidget);
    expect(find.text('₹1,500'), findsOneWidget);

    await tester.tap(find.text('Close Day'));
    await tester.pump();
    expect(find.text('Enter the cash you counted'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Cash Counted *'), '1450');
    await tester.pump();
    expect(find.text('₹50 short'), findsOneWidget);
    await tester.tap(find.text('Close Day'));
    await tester.pump();
    expect(find.text('Please say why the cash differs'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Reason for the Difference *'), 'Tea');
    await tester.tap(find.text('Close Day'));
    await settleApp(tester);

    expect(find.text('Update Closing'), findsOneWidget);
    expect(find.text('Expected ₹1,500 • Counted ₹1,450'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Cash Counted *'), '1500');
    await tester.enterText(find.widgetWithText(TextFormField, 'Tea'), '');
    await tester.pump();
    await tester.tap(find.text('Update Closing'));
    await settleApp(tester);
    expect(find.text('Expected ₹1,500 • Counted ₹1,500'), findsOneWidget);
    expect(await tester.runAsync(_dao.getHistory), hasLength(2));
  });

  testWidgets('a changed day is marked, and opens with a warning', (tester) async {
    await tester.runAsync(() async {
      await _close(_day, 0);
      await addBill(paid: 600);
    });
    await openScreen(tester, const CashClosingScreen());
    expect(find.textContaining('changed after it was closed'), findsNothing);
    await tester.tap(find.text('Records changed after closing'));
    await settleApp(tester);
    expect(find.textContaining('Payments: ₹0 when closed, ₹600 now.'), findsOneWidget);
    expect(find.text('Update Closing'), findsOneWidget);
  });
}
