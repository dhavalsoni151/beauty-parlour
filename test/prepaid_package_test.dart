import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/coupon.dart';
import 'package:beauty_parlour/core/models/prepaid.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

final _dao = PrepaidDao();
final _now = DateTime.now();
final _today = isoDate(_now);
const _later = '2099-01-01';

Future<int> _sell({
  int sessions = 3,
  double price = 1000,
  double paid = 1000,
  String expiry = _later,
}) =>
    _dao.sellPackage(
        customerId: 1,
        serviceId: 1,
        serviceName: 'Cut',
        sessions: sessions,
        price: price,
        paid: paid,
        expiryDate: expiry);

/// A new bill of customer 1 with these services, offered what they have.
Future<BillDraft> _draft(List<int> serviceIds, {DateTime? date}) async {
  final services = await ServiceDao().getServices();
  final bill = BillDraft()..visitDate = date ?? _now;
  for (final id in serviceIds) {
    bill.toggle(services.firstWhere((s) => s.id == id));
  }
  return bill
    ..offer([...await _dao.getOpenPackages(customerId: 1), ...await _dao.getUsable(1)]);
}

Future<int> _saveBill(BillDraft bill, {int customerId = 1}) {
  final date = bill.visitDate.toIso8601String();
  return VisitDao().insertVisit(
    bill.toVisit(customerId: customerId, visitDate: date, createdDate: date),
    [for (final l in bill.lines) l.toVisitService(date)],
    bill.toPayments(date),
  );
}

Future<Map<String, dynamic>> _report() {
  final range = DateRange.today();
  return ReportDao()
      .getDashboardStats(range.start.toIso8601String(), range.endExclusive.toIso8601String());
}

Matcher _refuses(String why) =>
    throwsA(isA<UserMessageException>().having((e) => e.message, 'message', contains(why)));

void main() {
  useTestDatabase();

  test('sessions are used one by one and come to exactly the price', () async {
    await addParlourData();
    final id = await _sell();
    expect((await _report())['collected'], 1000);
    expect((await _report())['net_sales'], 0, reason: 'no service was given yet');

    final used = <double>[];
    for (var i = 0; i < 3; i++) {
      final bill = await _draft([1]);
      expect(bill.lines.single.isSession, isTrue);
      used.add(bill.total);
      expect((bill.pending, bill.receivedNow), (0, 0));
      await _saveBill(bill);
    }
    expect(used, [333, 333, 334]);
    final package = await _dao.get(id);
    expect((package.sessionsLeft, package.balance, package.used), (0, 0, 1000));
    final report = await _report();
    expect((report['collected'], report['net_sales']), (1000, 1000));

    // Used up: the next one is charged as usual.
    expect(await _dao.getOpenPackages(customerId: 1), isEmpty);
    expect((await _draft([1])).total, 200);
  });

  test('a cancelled bill or payment returns its session', () async {
    await addParlourData();
    final id = await _sell();
    final first = await _saveBill(await _draft([1]));
    final second = await _saveBill(await _draft([1]));
    await VisitDao().cancelVisit(first, 'Mistake');
    expect((await _dao.get(id)).sessionsLeft, 2);
    final payment = (await VisitDao().get(second))!.payments.single;
    expect(payment.label, 'Prepaid package');
    await PaymentDao().cancel(payment.id!, 'Mistake');
    final package = await _dao.get(id);
    expect((package.sessionsLeft, package.balance), (3, 1000));
    expect((await VisitDao().get(second))!.pendingAmount, 333);
    expect((await _report())['collected'], 1000);
  });

  test('only sessions that are paid for can be used', () async {
    await addParlourData();
    final id = await _sell(paid: 400);
    expect((await _dao.get(id)).unpaid, 600);
    await _saveBill(await _draft([1]));
    var bill = await _draft([1]);
    expect(bill.lines.single.isSession, isFalse);
    expect(bill.problemWith(bill.prepaid.single), contains('₹266 more must be paid'));
    expect(bill.total, 200);

    await expectLater(_dao.payPackage(id, 601, PaymentMethod.upi), _refuses('Only ₹600'));
    await _dao.payPackage(id, 266, PaymentMethod.upi);
    bill = await _draft([1]);
    expect(bill.total, 333);
    await _dao.payPackage(id, 334, PaymentMethod.cash);
    await expectLater(_dao.payPackage(id, 1, PaymentMethod.cash), _refuses('Nothing is left'));
    expect((await _dao.get(id)).unpaid, 0);
  });

  test('an expired, ended or foreign package is refused when saving', () async {
    await addParlourData();
    final id = await _sell(expiry: _today);
    final bill = await _draft([1]);
    bill.visitDate = _now.add(const Duration(days: 1));
    await expectLater(_saveBill(bill), _refuses('It expired on'));
    bill.limitPayments();
    expect(bill.lines.single.isSession, isFalse, reason: 'the date was changed on the screen');
    bill.visitDate = _now;
    bill.limitPayments();
    await expectLater(_saveBill(bill, customerId: 2), _refuses('another customer'));

    await _dao.setExpiry(id, _later);
    await _dao.endPackage(id, 600, PaymentMethod.cash, 'Moving away');
    await expectLater(_saveBill(bill), _refuses('was ended'));
    expect((await _report())['collected'], 400, reason: 'the rest was kept');
    expect(await _dao.getOpenPackages(), isEmpty);
    await expectLater(_dao.endPackage(id, 0, PaymentMethod.cash, 'x'), _refuses('already ended'));

    // Ending it by mistake can be taken back.
    for (final line in await _dao.getHistory(id)) {
      if (line.type == PrepaidEntryType.ended || line.type == PrepaidEntryType.refunded) {
        expect(line.canCancel, isTrue);
        await _dao.cancelEntry(line.entryId!, 'Mistake');
      }
    }
    expect((await _dao.get(id)).balance, 1000);
    await _saveBill(bill);
    expect((await _dao.get(id)).sessionsLeft, 2);
  });

  test('a discount or coupon leaves the session alone', () async {
    await addParlourData();
    await _sell();
    final bill = await _draft([1, 2])
      ..setDiscountType(DiscountType.percent)
      ..setDiscount(50)
      ..limitPayments();
    expect((bill.subtotal, bill.discountable, bill.total), (1133, 800, 733));
    expect(bill.prepaidUsed, 333);
    bill
      ..setDiscountType(DiscountType.fixed)
      ..setDiscount(1000);
    expect(bill.discountAmount, 800, reason: 'no more than the rest of the bill');

    await CouponDao().save(const Coupon(
        code: 'BIG',
        type: DiscountType.fixed,
        value: 100,
        minBill: 1000,
        startDate: '2020-01-01',
        expiryDate: _later,
        createdDate: billDate));
    bill
      ..applyCoupon((await CouponDao().findByCode('BIG'))!)
      ..limitPayments();
    await expectLater(_saveBill(bill), _refuses('₹1,000'));
  });

  test('a session can be left out, and that is kept with an unfinished bill', () async {
    await addParlourData();
    await _sell();
    final bill = await _draft([1]);
    bill.usePrepaid(bill.prepaid.single, false);
    expect((bill.total, bill.prepaidUsed), (200, 0));
    final again = BillDraft.fromJson(bill.toJson())..offer(await _dao.getOpenPackages(customerId: 1));
    expect(again.total, 200);
    again.usePrepaid(again.prepaid.single, true);
    expect(again.total, 333);
    // Someone else's bill has the usual price again.
    again.offer(const []);
    expect(again.total, 200);
  });

  test('a saved bill keeps the service its session paid for', () async {
    await addParlourData();
    await _sell();
    final id = await _saveBill(await _draft([1, 2]));
    final bill = BillDraft.edit((await VisitDao().get(id))!);
    expect((bill.lines.first.isSession, bill.discountable), (true, 800));
    bill.setDiscount(300);
    final visit = bill.toVisit(customerId: 1, visitDate: _now.toIso8601String(), createdDate: billDate);
    await VisitDao().updateVisit(visit, [for (final l in bill.lines) l.toVisitService(billDate)]);
    expect((await VisitDao().get(id))!.pendingAmount, 500);
    await expectLater(
        VisitDao().updateVisit(visit, [bill.lines.last.toVisitService(billDate)]),
        _refuses('Cut was paid with a package session'));
  });

  test('two packages of one service are used one after the other', () async {
    await addParlourData();
    await _sell(sessions: 1, price: 150, paid: 150);
    await _sell(sessions: 1, price: 180, paid: 180, expiry: _today);
    final bill = await _draft([1]);
    expect(bill.total, 180, reason: 'the first to expire goes first');
    expect(bill.prepaid.where((p) => p.amount > 0), hasLength(1));
    await _saveBill(bill);
    expect((await _draft([1])).total, 150);
  });

  test('a package that makes no sense is refused', () async {
    await addParlourData();
    await expectLater(_sell(sessions: 0), _refuses('at least one session'));
    await expectLater(_sell(sessions: 5, price: 4, paid: 0), _refuses('worth ₹1'));
    await expectLater(_sell(paid: 1001), _refuses('Only ₹1,000'));
    await expectLater(_sell(paid: -1), _refuses('above ₹0'));
    expect(await _dao.getOpenPackages(), isEmpty, reason: 'nothing is saved halfway');
  });

  testWidgets('selling a package, using it and ending it', (tester) async {
    await tester.runAsync(addParlourData);
    final settings = SettingsProvider();
    await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow'));
    await tester.runAsync(settings.loadSettings);
    await openWholeApp(tester, settings);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));

    router.push('/customer/1/profile').ignore();
    await settleApp(tester);
    await tester.tap(find.byTooltip('More for this customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sell Prepaid Package'));
    await settleApp(tester);
    await tester.tap(find.text('Sell'));
    await settleApp(tester);
    expect(find.text('Enter the price'), findsOneWidget);
    await tester.tap(find.text('Choose the Service'));
    await tester.pumpAndSettle();
    await chooseService(tester, 'Cut');
    await settleApp(tester);
    expect(find.text('1000'), findsOneWidget, reason: '5 × ₹200');
    await tester.enterText(find.widgetWithText(TextFormField, 'Price for All *'), '800');
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount Received'), '320');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sell'));
    await settleApp(tester);
    expect(find.text('5 of 5 sessions left'), findsOneWidget);
    expect(find.text('₹480'), findsOneWidget, reason: 'still to pay');

    router.go('/');
    router.push('/new-visit?customerId=1').ignore();
    await settleApp(tester);
    expect(find.text('Cut package: 5 of 5 sessions left'), findsOneWidget);
    await chooseService(tester, 'Cut');
    expect(find.text('Package session'), findsOneWidget);
    await continueToPayment(tester);
    expect(find.text('₹160 from the package. 4 left after this'), findsOneWidget);
    expect(find.text('Paid in full'), findsOneWidget);
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    final visit = await tester.runAsync(() async => (await VisitDao().getVisits()).single);
    expect((visit!.finalTotal, visit.totalPaid), (160, 160));

    router.go('/');
    router.push('/prepaid').ignore();
    await settleApp(tester);
    expect(find.text('Asha, Cut'), findsOneWidget);
    await tester.tap(find.text('4 of 5 left'));
    await settleApp(tester);
    await tester.tap(find.byTooltip('More for this package'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End Package'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount *'), '0');
    await tester.enterText(find.widgetWithText(TextFormField, 'Reason *'), 'Moving away');
    await tester.tap(find.widgetWithText(ElevatedButton, 'End Package'));
    await settleApp(tester);
    expect(find.text('Ended'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
