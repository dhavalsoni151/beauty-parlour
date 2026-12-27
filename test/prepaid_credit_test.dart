import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/prepaid.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/customers/credit_screen.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

final _dao = PrepaidDao();
final _today = isoDate(DateTime.now());

Future<double> _credit(int customerId) async => (await _dao.getCredit(customerId))?.balance ?? 0;

Future<Map<String, dynamic>> _report() {
  final range = DateRange.today();
  return ReportDao()
      .getDashboardStats(range.start.toIso8601String(), range.endExclusive.toIso8601String());
}

Matcher _refuses(String why) =>
    throwsA(isA<BillException>().having((e) => e.message, 'message', contains(why)));

void main() {
  useTestDatabase();

  test('credit counts as collected once, when it is received', () async {
    final asha = await addBillCustomer();
    await _dao.addCredit(asha, 1000, PaymentMethod.cash);
    var report = await _report();
    expect(report['collected'], 1000);
    expect(report['net_sales'], 0, reason: 'no service was given yet');
    expect((await CashClosingDao().getDay(_today)).cashReceived, 1000);

    final bill = await addBill(customerId: asha, total: 600, date: DateTime.now().toIso8601String());
    final credit = (await _dao.getCredit(asha))!;
    expect(await PaymentDao().receive(bill, 600, PaymentMethod.cash, prepaidId: credit.id), 600);
    report = await _report();
    expect(report['collected'], 1000);
    expect(report['net_sales'], 600);
    expect(report['prepaid_used'], 600);
    expect((await CashClosingDao().getDay(_today)).cashReceived, 1000);
    expect((await VisitDao().get(bill))!.paymentStatus, PaymentStatus.paid);
    expect((await VisitDao().get(bill))!.payments.single.label, 'Credit');
    expect(await _credit(asha), 400);

    await _dao.refund(credit.id!, 400, PaymentMethod.upi, 'Moving away');
    report = await _report();
    expect(report['collected'], 600);
    expect((await CashClosingDao().getDay(_today)).cashReceived, 1000, reason: 'not from the drawer');
    expect(await _credit(asha), 0);
  });

  test('credit never goes below zero or to another customer', () async {
    final asha = await addBillCustomer();
    final bina = await addBillCustomer();
    await _dao.addCredit(asha, 100, PaymentMethod.cash);
    final id = (await _dao.getCredit(asha))!.id!;
    await expectLater(_dao.refund(id, 101, PaymentMethod.cash, 'x'), _refuses('₹1 too little'));
    final bill = await addBill(customerId: asha, total: 500);
    await expectLater(
        PaymentDao().receive(bill, 101, PaymentMethod.cash, prepaidId: id), _refuses('too little'));
    final other = await addBill(customerId: bina, total: 50);
    await expectLater(PaymentDao().receive(other, 50, PaymentMethod.cash, prepaidId: id),
        _refuses('another customer'));
    for (final amount in [0.0, -5.0, double.nan]) {
      await expectLater(_dao.addCredit(asha, amount, PaymentMethod.cash), _refuses('above ₹0'));
    }
    expect((await VisitDao().get(bill))!.totalPaid, 0);
    expect(await _credit(asha), 100);

    await PaymentDao().receive(bill, 100, PaymentMethod.cash, prepaidId: id);
    final added = (await _dao.getHistory(id)).firstWhere((l) => l.entryId != null);
    await expectLater(_dao.cancelEntry(added.entryId!, 'Mistake'), _refuses('too little'));
    expect((await _dao.getHistory(id)).any((l) => l.isCancelled), isFalse);
  });

  test('cancelling a payment or bill gives the credit back', () async {
    final asha = await addBillCustomer();
    await _dao.addCredit(asha, 500, PaymentMethod.cash);
    final id = (await _dao.getCredit(asha))!.id!;
    final bill = await addBill(customerId: asha, total: 300);
    await PaymentDao().receive(bill, 300, PaymentMethod.cash, prepaidId: id);
    final payment = (await PaymentDao().getForVisit(bill)).single;
    await expectLater(PaymentDao().correct(payment.id!, 'x', 200, PaymentMethod.cash),
        _refuses('only be cancelled'));
    await PaymentDao().cancel(payment.id!, 'Paid by cash');
    expect(await _credit(asha), 500);
    expect((await VisitDao().get(bill))!.pendingAmount, 300);

    await PaymentDao().receive(bill, 300, PaymentMethod.cash, prepaidId: id);
    await VisitDao().cancelVisit(bill, 'Wrong customer');
    expect(await _credit(asha), 500);
    expect((await _report())['collected'], 500);
    expect([for (final l in await _dao.getHistory(id)) l.isCancelled],
        unorderedEquals([true, true, false]));
  });

  test('an overpayment becomes credit, and goes when its bill is cancelled', () async {
    final asha = await addBillCustomer();
    final bill = await addBill(customerId: asha, total: 900);
    expect(await PaymentDao().receive(bill, 1000, PaymentMethod.cash), 900);
    expect(await _credit(asha), 0, reason: 'change was given unless told otherwise');

    final second = await addBill(customerId: asha, total: 900);
    expect(await PaymentDao().receive(second, 1000, PaymentMethod.cash, keepExtra: true), 900);
    expect(await _credit(asha), 100);
    expect((await _report())['collected'], 1900);

    final third = await addBill(customerId: asha, total: 100);
    final id = (await _dao.getCredit(asha))!.id!;
    await PaymentDao().receive(third, 100, PaymentMethod.cash, prepaidId: id);
    await expectLater(VisitDao().cancelVisit(second, 'x'), _refuses('has been used since'));
    expect((await VisitDao().get(second))!.isCancelled, isFalse);
    await VisitDao().cancelVisit(third, 'x');
    await VisitDao().cancelVisit(second, 'x');
    expect(await _credit(asha), 0);
    expect((await _report())['collected'], 900);
  });

  test('a bill that used credit stays with its customer', () async {
    final asha = await addBillCustomer();
    final bina = await addBillCustomer();
    await _dao.addCredit(asha, 500, PaymentMethod.cash);
    final bill = await addBill(customerId: asha, total: 300);
    await PaymentDao().receive(bill, 300, PaymentMethod.cash,
        prepaidId: (await _dao.getCredit(asha))!.id);
    final visit = (await VisitDao().get(bill))!;
    final moved = Visit.fromMap({...visit.toMap(), 'customer_id': bina});
    await expectLater(VisitDao().updateVisit(moved, visit.services), _refuses('someone else'));
    await VisitDao().updateVisit(visit, visit.services);
  });

  test('a new bill uses credit first, then the money received', () async {
    final bill = BillDraft()..lines.add(BillLine(service: billService(700), price: 700));
    bill.offer([const Prepaid(id: 7, kind: PrepaidKind.credit, createdDate: '', balance: 500)]);
    expect(bill.prepaidUsed, 0, reason: 'only when chosen');
    bill.setPaid(bill.payments.single, 700);
    bill.usePrepaid(bill.prepaid.single, true);
    expect([for (final p in bill.toPayments('')) (p.amount, p.prepaidId)], [(500, 7), (200, null)]);
    expect(bill.receivedNow, 200);
    expect(bill.status, PaymentStatus.paid);
    bill.extra = 50;
    expect(bill.extraToSave, (amount: 50.0, method: PaymentMethod.cash));

    // A smaller bill uses less credit and receives nothing, so there is no extra.
    bill.lines.single.price = 300;
    bill.limitPayments();
    expect((bill.prepaidUsed, bill.receivedNow, bill.extraToSave), (300, 0, null));

    // An unfinished bill uses it again only after it is offered again.
    final kept = BillDraft.fromJson(bill.toJson());
    expect(kept.prepaidUsed, 0);
    expect(kept.toJson()['prepaid'], [7]);
    kept.offer([const Prepaid(id: 7, kind: PrepaidKind.credit, createdDate: '', balance: 120)]);
    expect(kept.prepaidUsed, 120);
  });

  test('a backup brings the credit back', () async {
    final asha = await addBillCustomer();
    await _dao.addCredit(asha, 500, PaymentMethod.cash, note: 'Diwali');
    final id = (await _dao.getCredit(asha))!.id!;
    await PaymentDao().receive(await addBill(customerId: asha, total: 200), 200, PaymentMethod.cash,
        prepaidId: id);
    final backup = await BackupService().exportAllData();
    await _dao.refund(id, 300, PaymentMethod.cash, 'x');
    await BackupService().importData(backup);
    expect(await _credit(asha), 300);
    expect((await _dao.getHistory(id)).map((l) => l.amount), unorderedEquals([500, -200]));
  });

  test('updating the app keeps old payments and adds credit', () async {
    final asha = await addBillCustomer();
    await addBill(customerId: asha, total: 500, paid: 500);
    final db = await AppDatabase.instance.database;
    await db.execute('PRAGMA foreign_keys = OFF');
    await db.execute('DROP INDEX idx_payments_prepaid');
    await db.execute('ALTER TABLE payments DROP COLUMN prepaid_id');
    await db.execute('DROP TABLE prepaid_entries');
    await db.execute('DROP TABLE prepaid');
    await db.execute('PRAGMA user_version = 21');
    await AppDatabase.instance.close();

    final payment = (await PaymentDao().getForVisit(1)).single;
    expect((payment.amount, payment.isPrepaid), (500, false));
    await _dao.addCredit(asha, 100, PaymentMethod.upi);
    expect(await _credit(asha), 100);
  });

  testWidgets('credit is added, used on a new bill and given back', (tester) async {
    await tester.runAsync(addParlourData);
    await openScreen(tester, const CreditScreen(customerId: 1));
    expect(find.text('No Credit Yet'), findsOneWidget);
    await tester.tap(find.text('Add Credit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '500');
    await tester.tap(find.text('Add'));
    await settleApp(tester);
    expect(find.text('₹500'), findsOneWidget);
    expect(find.text('+ ₹500'), findsOneWidget);

    await openScreen(tester, const NewVisitScreen(key: Key('bill'), preselectedCustomerId: 1));
    await chooseService(tester, 'Colour');
    await continueToPayment(tester);
    await tester.tap(find.widgetWithText(SwitchListTile, 'Credit'));
    await tester.pumpAndSettle();
    expect(find.text('Using ₹500 of ₹500'), findsOneWidget);
    await tester.tap(find.text('Rest ₹300').evaluate().isEmpty
        ? find.text('Full ₹300')
        : find.text('Rest ₹300'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep Extra as Credit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, '200');
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(find.text('Kept as credit'), findsOneWidget);
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    expect(tester.takeException(), isNull);
    expect(await tester.runAsync(() => _credit(1)), 200);

    await tester.pumpWidget(const SizedBox()); // closes the dialog about the saved bill
    await openScreen(tester, const CreditScreen(customerId: 1));
    await tester.tap(find.text('Give Back'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '201');
    await tester.enterText(find.byType(TextFormField).last, 'Asked for it');
    await tester.tap(find.text('Give Back').last);
    await tester.pumpAndSettle();
    expect(find.text('The most is ₹200'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '200');
    await tester.tap(find.text('Give Back').last);
    await settleApp(tester);
    expect(await tester.runAsync(() => _credit(1)), 0);
    expect(find.text('- ₹200'), findsOneWidget);
  });
}
