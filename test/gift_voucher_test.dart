import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/prepaid.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

final _dao = PrepaidDao();
final _now = DateTime.now();
final _today = isoDate(_now);
const _later = '2099-01-01';

Future<Prepaid> _sell(double value, {String expiry = _later, String? buyer}) async => _dao.get(
    await _dao.sellVoucher(value: value, expiryDate: expiry, method: PaymentMethod.cash, buyer: buyer));

/// A new bill for a cut, ₹200, or with [colour] for ₹1,000.
Future<BillDraft> _draft({bool colour = false}) async {
  final bill = BillDraft();
  for (final s in await ServiceDao().getServices()) {
    if (s.name == 'Cut' || (colour && s.name == 'Colour')) bill.toggle(s);
  }
  return bill;
}

Future<int> _saveBill(BillDraft bill, {int customerId = 1}) {
  final date = bill.visitDate.toIso8601String();
  return VisitDao().insertVisit(
    bill.toVisit(customerId: customerId, visitDate: date, createdDate: date),
    [for (final l in bill.lines) l.toVisitService(date)],
    bill.toPayments(date),
  );
}

Future<double> _collected() async {
  final range = DateRange.today();
  return (await ReportDao().getDashboardStats(
      range.start.toIso8601String(), range.endExclusive.toIso8601String()))['collected'] as double;
}

Matcher _refuses(String why) =>
    throwsA(isA<UserMessageException>().having((e) => e.message, 'message', contains(why)));

void main() {
  useTestDatabase();

  test('codes are unique, and found however they are typed', () async {
    final codes = {for (var i = 0; i < 500; i++) Prepaid.newCode()};
    expect(codes, hasLength(500));
    expect(codes.every((c) => RegExp(r'^[2-9A-HJKMNP-Z]{8}$').hasMatch(c)), isTrue);

    final next = ['AAAA2222', 'AAAA2222', 'BBBB3333'].iterator;
    String code() => (next..moveNext()).current;
    for (var i = 0; i < 2; i++) {
      await _dao.sellVoucher(
          value: 100, expiryDate: _later, method: PaymentMethod.cash, newCode: code);
    }
    expect((await _dao.findVoucher(' bbbb-3333 '))!.codeLabel, 'BBBB-3333');
    expect(await _dao.findVoucher('CCCC4444'), isNull);
    expect(await _dao.findVoucher(''), isNull);
  });

  test('a voucher is used in parts by anyone, and counted once', () async {
    await addParlourData();
    final voucher = await _sell(500, buyer: 'Ravi');
    expect(await _collected(), 500);

    final first = await _draft()..addVoucher(voucher);
    expect((first.total, first.prepaidUsed, first.receivedNow), (200, 200, 0));
    await _saveBill(first, customerId: 1);
    final second = await _draft(colour: true)..addVoucher(await _dao.get(voucher.id!));
    expect((second.total, second.prepaidUsed, second.pending), (1000, 300, 700));
    final bill = await _saveBill(second, customerId: 2);
    expect((await VisitDao().get(bill))!.payments.single.label, 'Gift voucher');
    expect(await _collected(), 500);

    final used = await _dao.get(voucher.id!);
    expect(used.balance, 0);
    expect(used.problemOn(_today), 'Nothing is left on this voucher.');
    expect(await _dao.getOpenVouchers(), isEmpty);

    // Cancelling the bill puts its part back.
    await VisitDao().cancelVisit(bill, 'Mistake');
    expect((await _dao.get(voucher.id!)).balance, 300);
  });

  test('an expired or used voucher is refused when saving', () async {
    await addParlourData();
    final expired = await _sell(500, expiry: '2025-01-01');
    final bill = await _draft()..addVoucher(expired);
    expect(bill.prepaidUsed, 0);
    expect(bill.problemWith(bill.prepaid.single), contains('It expired on'));

    final voucher = await _sell(150);
    final one = await _draft()..addVoucher(voucher);
    final two = await _draft()..addVoucher(voucher);
    await _saveBill(one);
    await expectLater(_saveBill(two), _refuses('Nothing is left'));

    final ends = await _sell(150, expiry: _today);
    final late = await _draft()..addVoucher(ends);
    late.visitDate = _now.add(const Duration(days: 1));
    await expectLater(_saveBill(late), _refuses('It expired on'));
    expect(await VisitDao().getVisits(), hasLength(1));
  });

  test('a voucher stays on an unfinished bill, and goes before credit', () async {
    await addParlourData();
    await _dao.addCredit(1, 1000, PaymentMethod.cash);
    final voucher = await _sell(150);
    final bill = await _draft()
      ..offer(await _dao.getUsable(1))
      ..addVoucher(voucher);
    bill.usePrepaid(bill.prepaid.last, true);
    expect([for (final p in bill.prepaid) p.amount], [150, 50]);

    final again = BillDraft.fromJson(bill.toJson());
    expect(again.voucherIds, {voucher.id});
    again.offer(await _dao.getUsable(1, vouchers: again.voucherIds));
    expect([for (final p in again.prepaid) p.amount], [150, 50]);
    expect(await _dao.getUsable(1), hasLength(1), reason: 'never offered without its code');
  });

  test('only an unused voucher is given back', () async {
    await addParlourData();
    final unused = await _sell(500);
    await _dao.giveBackVoucher(unused.id!, PaymentMethod.cash, 'Not wanted');
    expect(await _collected(), 0);
    expect((await _dao.get(unused.id!)).problemOn(_today), isNotNull);
    await expectLater(
        _dao.giveBackVoucher(unused.id!, PaymentMethod.cash, 'x'), _refuses('above ₹0'));

    final used = await _sell(500);
    await _saveBill(await _draft()..addVoucher(used));
    await expectLater(
        _dao.giveBackVoucher(used.id!, PaymentMethod.cash, 'x'), _refuses('was used'));
    await expectLater(_sell(0), _refuses('above ₹0'));
  });

  testWidgets('selling a voucher and paying a bill with it', (tester) async {
    await tester.runAsync(addParlourData);
    final settings = SettingsProvider();
    await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow'));
    await tester.runAsync(settings.loadSettings);
    await openWholeApp(tester, settings);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));

    router.push('/prepaid').ignore();
    await settleApp(tester);
    expect(find.text('Nothing Prepaid Yet'), findsOneWidget);
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Sell Gift Voucher'));
    await settleApp(tester);
    await tester.tap(find.text('Sell'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the value'), findsOneWidget);
    await tester.tap(find.text('₹500'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Bought By (Optional)'), 'Ravi');
    await tester.tap(find.text('Sell'));
    await settleApp(tester);
    final voucher = (await tester.runAsync(_dao.getOpenVouchers))!.single;
    expect(find.text(voucher.codeLabel), findsOneWidget);
    await tester.tap(find.text('Share Voucher'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Code: ${voucher.codeLabel}'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    router.go('/');
    router.push('/new-visit?customerId=2').ignore();
    await settleApp(tester);
    await chooseService(tester, 'Cut');
    await continueToPayment(tester);
    await tester.tap(find.text('Use a Gift Voucher'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Code'), 'WRONG');
    await tester.tap(find.text('Use'));
    await settleApp(tester);
    expect(find.text('There is no voucher with this code.'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextField, 'Code'), voucher.codeLabel.toLowerCase());
    await tester.tap(find.text('Use'));
    await settleApp(tester);
    expect(find.text('Using ₹200 of ₹500'), findsOneWidget);
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    expect((await tester.runAsync(() => _dao.get(voucher.id!)))!.balance, 300);

    router.go('/');
    router.push('/voucher/${voucher.id}').ignore();
    await settleApp(tester);
    await tester.tap(find.byTooltip('More for this voucher'));
    await tester.pumpAndSettle();
    expect(find.text('Give Back'), findsNothing, reason: 'part of it was used');
    expect(tester.takeException(), isNull);
  });
}
