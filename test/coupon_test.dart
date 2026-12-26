import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/coupon.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/coupons/coupons_screen.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:beauty_parlour/shared/utils/bill_receipt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

Coupon _coupon({
  int? id,
  String code = 'DIWALI10',
  DiscountType type = DiscountType.percent,
  double value = 10,
  String end = '2099-12-31',
  double minBill = 500,
  int? limit,
  bool active = true,
}) =>
    Coupon(
      id: id,
      code: code,
      type: type,
      value: value,
      startDate: '2026-01-10',
      expiryDate: end,
      minBill: minBill,
      usageLimit: limit,
      isActive: active,
      createdDate: billDate,
    );

Future<Coupon> _save(Coupon c) async {
  await CouponDao().save(c);
  return (await CouponDao().findByCode(c.code))!;
}

/// Saves a bill of [subtotal] with [coupon] for a new customer.
Future<int> _bill(Coupon coupon, {double subtotal = 1000, String date = billDate}) async {
  final customer = await addBillCustomer();
  final draft = BillDraft()
    ..lines.add(BillLine(service: billService(subtotal), price: subtotal))
    ..applyCoupon(coupon);
  return VisitDao().insertVisit(
      draft.toVisit(customerId: customer, visitDate: date, createdDate: billDate),
      [billLine(subtotal)],
      []);
}

Matcher _refused(String part) =>
    throwsA(isA<BillException>().having((e) => e.message, 'message', contains(part)));

void main() {
  useTestDatabase();

  test('a coupon gives its discount and is recorded on the bill', () async {
    final id = await _bill(await _save(_coupon()));
    final visit = (await VisitDao().get(id))!;
    expect([visit.couponCode, visit.couponValue, visit.discountAmount, visit.finalTotal],
        ['DIWALI10', 10, 100, 900]);
    expect(billMessage(visit, 'P'), contains('Discount (DIWALI10): ₹100'));
    expect((await CouponDao().findByCode(' diwali10 '))!.used, 1);
  });

  test('the rules are checked again when saving, and nothing is saved', () async {
    Future<void> refused(Coupon c, String reason, {double subtotal = 1000, String? date}) async {
      final saved = await _save(c);
      await expectLater(_bill(saved, subtotal: subtotal, date: date ?? billDate), _refused(reason));
    }

    await refused(_coupon(code: 'A'), 'at least ₹500', subtotal: 499);
    await refused(_coupon(code: 'B', end: '2026-01-14'), 'ended on 14-Jan-2026');
    await refused(_coupon(code: 'C'), 'starts on 10-Jan-2026', date: '2026-01-09T10:00:00.000');
    await refused(_coupon(code: 'D', active: false), 'not active');
    expect(await VisitDao().getVisits(), isEmpty);
    // The first and last day are included.
    await _bill(await _save(_coupon(code: 'E', end: '2026-01-15')));

    final changed = await _save(_coupon(code: 'F'));
    await CouponDao().save(_coupon(id: changed.id, code: 'F', value: 5));
    await expectLater(_bill(changed), _refused('was changed'));
  });

  test('a cancelled bill gives its use back', () async {
    final coupon = await _save(_coupon(limit: 1));
    final first = await _bill(coupon);
    await expectLater(_bill(coupon), _refused('used up'));
    await VisitDao().cancelVisit(first, 'Mistake');
    await _bill(coupon);
  });

  test('an edited bill keeps its coupon after it ends, but needs the minimum', () async {
    final coupon = await _save(_coupon(type: DiscountType.fixed, value: 600, limit: 1));
    final id = await _bill(coupon, subtotal: 500);
    await CouponDao().save(_coupon(
        id: coupon.id, type: DiscountType.fixed, value: 50, end: '2026-01-14', active: false));

    // The full ₹600 applies once the bill is large enough.
    Future<void> edit(double price) async {
      final draft = BillDraft.edit((await VisitDao().get(id))!)..lines.single.price = price;
      await VisitDao().updateVisit(
          draft.toVisit(customerId: 1, visitDate: billDate, createdDate: billDate),
          [billLine(price)]);
    }

    await edit(1000);
    expect((await VisitDao().get(id))!.finalTotal, 400);
    await expectLater(edit(400), _refused('at least ₹500'));

    final without = BillDraft.edit((await VisitDao().get(id))!)..removeCoupon();
    await VisitDao().updateVisit(
        without.toVisit(customerId: 1, visitDate: billDate, createdDate: billDate),
        [billLine(1000)]);
    final visit = (await VisitDao().get(id))!;
    expect([visit.couponId, visit.couponCode, visit.finalTotal], [null, null, 1000]);
  });

  test('codes are unique, and a used coupon cannot be deleted', () async {
    final coupon = await _save(_coupon());
    await expectLater(CouponDao().save(_coupon()), throwsA(isA<DuplicateException>()));
    final other = await _save(_coupon(code: 'OTHER'));
    await _bill(coupon);
    await expectLater(CouponDao().delete(coupon.id!), throwsA(isA<InUseException>()));
    await CouponDao().delete(other.id!);
    expect([for (final c in await CouponDao().getAll()) c.code], ['DIWALI10']);
  });

  test('coupons are in a backup, and an upgrade adds them', () async {
    final id = await _bill(await _save(_coupon()));
    final file = jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;
    await BackupService().importData(file);
    expect((await CouponDao().getAll()).single.used, 1);

    final db = await AppDatabase.instance.database;
    await db.execute('DROP TABLE coupons');
    for (final column in ['coupon_id', 'coupon_code', 'coupon_value']) {
      await db.execute('ALTER TABLE visits DROP COLUMN $column');
    }
    await db.execute('PRAGMA user_version = 18');
    await AppDatabase.instance.close();
    expect(await CouponDao().getAll(), isEmpty);
    expect((await VisitDao().get(id))!.finalTotal, 900);
  });

  testWidgets('a coupon is typed in on a bill, and can be removed', (tester) async {
    await tester.runAsync(() async {
      await addParlourData();
      await CouponDao().save(_coupon());
      await CouponDao().save(_coupon(code: 'BIG', minBill: 5000));
    });
    await openScreen(tester, const NewVisitScreen());
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await settleApp(tester);
    }

    await tap(find.text('Asha'));
    await tap(find.text('Colour'));
    await tap(find.text('Continue'));
    await tap(find.text('Discount'));
    await tap(find.text('Apply Coupon'));
    expect(find.text('DIWALI10 (10% off)'), findsOneWidget);
    expect(find.textContaining('BIG'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Coupon Code'), 'big');
    await tap(find.text('Apply'));
    expect(find.text('Coupon BIG needs a bill of at least ₹5,000.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Coupon Code'), 'diwali10');
    await tap(find.text('Apply'));
    expect(find.text('Coupon DIWALI10 (10% off)'), findsOneWidget);
    expect(find.text('₹720'), findsOneWidget);

    await tap(find.byTooltip('Remove Coupon'));
    expect(find.text('₹720'), findsNothing);
    await tap(find.text('Discount'));
    await tap(find.text('Apply Coupon'));
    await tap(find.text('DIWALI10 (10% off)'));
    await tap(find.text('Save Bill'));
    expect(find.text('Visit Saved!'), findsOneWidget);
    final visit = (await tester.runAsync(() => VisitDao().get(1)))!;
    expect([visit.couponCode, visit.finalTotal], ['DIWALI10', 720]);
  });

  testWidgets('a coupon is created on its screen', (tester) async {
    await openScreen(tester, const CouponsScreen());
    expect(find.text('No Coupons'), findsOneWidget);
    Future<void> tap(String text) async {
      await tester.tap(find.text(text).last);
      await settleApp(tester);
    }

    await tap('Add Coupon');
    await tap('Save');
    expect(find.text('Enter a code'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Code *'), 'new200');
    await tap('Rupees');
    await tester.enterText(find.widgetWithText(TextFormField, 'Discount *'), '200');
    await tester.enterText(find.widgetWithText(TextFormField, 'Usage Limit (Optional)'), '5');
    await tap('Save');
    expect(find.text('NEW200'), findsOneWidget);
    expect(find.textContaining('Used 0 of 5'), findsOneWidget);
    final saved = (await tester.runAsync(CouponDao().getAll))!.single;
    expect([saved.type, saved.value, saved.startDate],
        [DiscountType.fixed, 200, isoDate(DateTime.now())]);
  });
}
