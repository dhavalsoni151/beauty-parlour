import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:beauty_parlour/shared/utils/bill_receipt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

Future<void> _turnOn([String percent = '2']) =>
    SettingsDao().setSetting(RewardDao.setting, percent);

Future<double> _balance(int customer) => RewardDao().getBalance(customer);

/// Saves a bill of [price], fully paid in cash, that uses [reward].
Future<int> _bill(int customer, double price, {double reward = 0}) {
  final bill = BillDraft()
    ..rewardBalance = reward
    ..useReward = reward > 0;
  bill.lines.add(BillLine(service: billService(price), price: price));
  bill.limitPayments();
  bill.setPaid(bill.payments.single, bill.total);
  return VisitDao().insertVisit(
      bill.toVisit(customerId: customer, visitDate: billDate, createdDate: billDate),
      [for (final l in bill.lines) l.toVisitService(billDate)],
      bill.toPayments(billDate));
}

Future<void> _edit(int id, void Function(BillDraft bill) change, {int? customer}) async {
  final bill = BillDraft.edit((await VisitDao().get(id))!);
  change(bill);
  await VisitDao().updateVisit(
      bill.toVisit(
          customerId: customer ?? bill.editing!.customerId,
          visitDate: billDate,
          createdDate: billDate),
      [for (final l in bill.lines) l.toVisitService(billDate)]);
}

void main() {
  useTestDatabase();

  test('nothing is earned until it is turned on, nor by older bills', () async {
    final asha = await addBillCustomer();
    final old = await _bill(asha, 1000);
    await _turnOn();
    await _edit(old, (bill) => bill.lines.single.quantity = 2);
    expect((await VisitDao().get(old))!.rewardEarned, 0);
    expect(await _balance(asha), 0);
  });

  test('a paid bill earns its share, which comes off a later one', () async {
    await _turnOn();
    final asha = await addBillCustomer();
    await _bill(asha, 1000);
    expect(await _balance(asha), 20);
    final id = await _bill(asha, 520, reward: 20);
    final visit = (await VisitDao().get(id))!;
    expect((visit.subtotal, visit.rewardUsed, visit.finalTotal, visit.totalPaid),
        (520, 20, 500, 500));
    expect(await _balance(asha), 10); // 2% of 500
    expect(receiptAmounts(visit).take(3),
        [('Subtotal', '₹520'), ('Loyalty reward', '- ₹20'), ('Total', '₹500')]);
    expect(billMessage(visit, 'Rose'), contains('You earned a reward of ₹10 '));
    final report = await ReportDao().getDashboardStats('2026-01-01', '2026-02-01');
    expect((report['gross_sales'], report['total_rewards'], report['net_sales'],
        report['collected']), (1520, 20, 1500, 1500));
  });

  test('a bill earns only once it is paid', () async {
    await _turnOn();
    final asha = await addBillCustomer();
    final id = await addBill(customerId: asha, total: 1000);
    expect(await _balance(asha), 0);
    await PaymentDao().receive(id, 1000, PaymentMethod.cash);
    expect(await _balance(asha), 20);
  });

  test('no more can be used than there is, nor by someone else', () async {
    await _turnOn();
    final asha = await addBillCustomer();
    final bina = await addBillCustomer();
    await _bill(asha, 1000);
    await expectLater(_bill(asha, 500, reward: 21), throwsA(isA<BillException>()));
    await expectLater(_bill(bina, 500, reward: 20), throwsA(isA<BillException>()));
    final id = await _bill(asha, 10, reward: 20); // only what the bill comes to
    expect((await VisitDao().get(id))!.finalTotal, 0);
    expect(await _balance(asha), 10);
    await expectLater(_edit(id, (_) {}, customer: bina), throwsA(isA<BillException>()));
  });

  test('cancelling a bill returns what it used and takes back what it earned', () async {
    await _turnOn();
    final asha = await addBillCustomer();
    final first = await _bill(asha, 1000);
    final second = await _bill(asha, 520, reward: 20);
    await VisitDao().cancelVisit(second, 'Mistake');
    expect(await _balance(asha), 20);
    final third = await _bill(asha, 520, reward: 20);
    await VisitDao().cancelVisit(first, 'Mistake');
    expect(await _balance(asha), -10); // later bills make up for it
    await _edit(third, (bill) => bill.lines.single.quantity = 2); // still possible
    expect(await _balance(asha), -20); // the edited bill isn't fully paid now
    await _bill(asha, 2000);
    expect(await _balance(asha), 20);
  });

  test('an edited bill keeps its percentage and its reward', () async {
    await _turnOn();
    final asha = await addBillCustomer();
    await _bill(asha, 1000);
    final id = await _bill(asha, 520, reward: 20);
    await _turnOn('10');
    await _edit(id, (bill) => bill.lines.single.quantity = 2);
    final visit = (await VisitDao().get(id))!;
    expect((visit.rewardUsed, visit.finalTotal, visit.rewardEarned, visit.pendingAmount),
        (20, 1020, 20, 520));
  });

  test('the reward comes off after the discount and is kept in an unfinished bill', () {
    final bill = BillDraft()
      ..rewardBalance = 50
      ..useReward = true
      ..rewardPercent = 2;
    bill.lines.add(BillLine(service: billService(1000), price: 1000));
    bill
      ..setDiscountType(DiscountType.percent)
      ..setDiscount(10);
    expect((bill.discountAmount, bill.rewardUsed, bill.total, bill.rewardEarned),
        (100, 50, 850, 17));
    final again = BillDraft.fromJson(bill.toJson())..rewardBalance = 50;
    expect(again.total, 850);
    again.setDiscount(100);
    expect((again.rewardUsed, again.total), (0, 0));
  });

  test('rewards are in a backup, and version 27 gets them', () async {
    await _turnOn();
    final asha = await addBillCustomer();
    await _bill(asha, 1000);
    await BackupService().importData(await BackupService().exportAllData());
    expect(await _balance(asha), 20);

    final db = await AppDatabase.instance.database;
    for (final column in ['reward_percent', 'reward_earned', 'reward_used']) {
      await db.execute('ALTER TABLE visits DROP COLUMN $column');
    }
    await db.execute('PRAGMA user_version = 27');
    await AppDatabase.instance.close();
    expect(await _balance(asha), 0);
    await _bill(asha, 500);
    expect(await _balance(asha), 10);
  });

  testWidgets('using the reward on the payment step', (tester) async {
    await tester.runAsync(() async {
      await _turnOn();
      await SettingsDao().setSetting('parlour_name', 'Rose');
    });
    await openNewVisit(tester);
    await tester.runAsync(() async {
      await _bill(1, 1000);
      await tester.element(find.byType(NewVisitScreen)).read<SettingsProvider>().loadSettings();
    });
    await tester.tap(find.text('Asha').last);
    await settleApp(tester);
    await chooseService(tester, 'Cut');
    await continueToPayment(tester);
    expect(find.text('₹20 to use'), findsOneWidget);
    await tester.tap(find.widgetWithText(SwitchListTile, 'Loyalty Reward'));
    await tester.pumpAndSettle();
    expect(find.text('- ₹20 of ₹20'), findsOneWidget);
    expect(find.text('Earns a reward of ₹4 once paid'), findsOneWidget);
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    await tester.runAsync(() async => expect((await VisitDao().get(2))!.finalTotal, 180));
  });
}
