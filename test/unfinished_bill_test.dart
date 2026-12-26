import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/coupon.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/package_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/dashboard/dashboard_screen.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:beauty_parlour/features/visits/unfinished_bill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

void main() {
  useTestDatabase();

  Future<String?> stored() => SettingsDao().getSetting(SettingsDao.unfinishedBill);

  Future<void> store() => UnfinishedBill(
        customerId: 1,
        customerName: 'Asha',
        step: 1,
        visitDate: DateTime(2026, 1, 15),
        appointmentId: null,
        bill: BillDraft()..toggle(_service),
      ).store();

  test('everything on a bill is kept', () {
    final bill = BillDraft()
      ..applyPackage(Package(
        id: 7,
        name: 'Bridal',
        packagePrice: 850,
        startDate: '',
        expiryDate: '',
        createdDate: billDate,
        services: const [
          PackageService(
              packageId: 7,
              serviceId: 9,
              categoryNameSnapshot: 'Skin',
              serviceNameSnapshot: 'Facial',
              normalPrice: 1000,
              packageServiceAmount: 850),
        ],
      ))
      ..toggle(_service)
      ..applyCoupon(const Coupon(
          id: 3,
          code: 'TEN',
          type: DiscountType.percent,
          value: 10,
          startDate: '',
          expiryDate: '',
          createdDate: billDate));
    bill.setPaid(bill.payments.first, 300);
    bill.split();
    bill.setPaid(bill.payments.last, 100);

    final kept = BillDraft.fromJson(jsonDecode(jsonEncode(bill.toJson())) as Map<String, dynamic>);
    Map<String, dynamic> saved(BillDraft b) => b
        .toVisit(customerId: 1, visitDate: billDate, createdDate: billDate, validPackage: b.package)
        .toMap();
    expect(saved(kept), saved(bill));
    expect([for (final l in kept.lines) l.toVisitService(billDate).toMap()],
        [for (final l in bill.lines) l.toVisitService(billDate).toMap()]);
    expect([for (final p in kept.payments) (p.method, p.amount)],
        [(PaymentMethod.cash, 300.0), (PaymentMethod.upi, 100.0)]);
  });

  test('a smaller bill lowers what was entered as paid', () {
    final bill = BillDraft()..toggle(_service);
    bill.setPaid(bill.payments.first, 150);
    bill.split();
    bill.setPaid(bill.payments.last, 50);
    bill.setDiscount(80);
    bill.limitPayments();
    expect([for (final p in bill.payments) p.amount], [120, 0]);
    bill.remove(bill.lines.single);
    expect(bill.paid, 0);
  });

  test('it stays out of backups, and a restore removes it', () async {
    await addParlourData();
    final before = await BackupService().exportAllData();
    await store();
    expect(jsonEncode(await BackupService().exportAllData()), isNot(contains('unfinished_bill')));
    await BackupService().importData(before);
    expect(await stored(), isNull);
  });

  test('saving a bill clears it, and a failed save keeps it', () async {
    await addParlourData();
    await store();
    await failOn('INSERT ON visit_services');
    await expectLater(addBill(), throwsA(anything));
    expect(await stored(), isNotNull);
    await (await AppDatabase.instance.database).execute('DROP TRIGGER fail');
    await addBill();
    expect(await stored(), isNull);
  });

  test('one that cannot be read is dropped', () async {
    await SettingsDao().setSetting(SettingsDao.unfinishedBill, '{"step":');
    expect(await UnfinishedBill.load(), isNull);
    expect(await stored(), isNull);
  });

  testWidgets('a bill can be continued after the app closed, and is saved once', (tester) async {
    await openNewVisit(tester);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await chooseService(tester, 'Colour');
    await continueToPayment(tester);
    await enterDiscount(tester, '100');
    await tester.enterText(find.widgetWithText(TextField, 'Amount Received'), '300');
    await settleApp(tester);

    await tester.pumpWidget(const SizedBox());
    await openScreen(tester, const DashboardScreen());
    expect(find.text('Asha, 1 service, ₹700'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await openScreen(tester, const NewVisitScreen());
    expect(find.text('This bill was not saved: Asha, 1 service, ₹700.'), findsOneWidget);
    await tester.tap(find.text('Continue Bill'));
    await settleApp(tester);
    expect(find.text('Partly paid, ₹400 still to pay'), findsOneWidget);
    expect(find.widgetWithText(TextField, '300'), findsOneWidget);
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    expect(find.text('Visit Saved!'), findsOneWidget);

    final rows = (await tester.runAsync(
        () async => (await AppDatabase.instance.database).query('visits')))!;
    expect([rows.single['final_total'], rows.single['total_paid']], [700, 300]);
    expect(await tester.runAsync(stored), isNull);
    await tester.pumpWidget(const SizedBox());
    await openScreen(tester, const NewVisitScreen());
    expect(find.text('Unfinished Bill'), findsNothing);
    // Asha came last, so she is listed before the others.
    expect(find.text('Recent'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Asha')).dy,
        lessThan(tester.getTopLeft(find.text('Bina')).dy));
    expect(find.text('Asha'), findsOneWidget);
  });

  testWidgets('leaving a bill asks first', (tester) async {
    final settings = SettingsProvider();
    await tester.runAsync(() async {
      await addParlourData();
      await SettingsDao().setSetting('parlour_name', 'Glow');
      await settings.loadSettings();
    });
    await openWholeApp(tester, settings);
    Future<void> tap(String text) async {
      await tester.tap(find.text(text).last);
      await settleApp(tester);
    }

    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await settleApp(tester);
    }

    // Nothing was entered, so there is nothing to ask.
    await tap('New Visit');
    await tap('Asha');
    await back();
    await back();
    expect(find.byType(NewVisitScreen), findsNothing);

    await tap('New Visit');
    await tap('Asha');
    await tap('Colour');
    await tap('Continue');
    await back();
    expect(find.text('Step 2 of 3'), findsOneWidget);
    await back();
    expect(find.text('Step 1 of 3'), findsOneWidget);
    await back();
    expect(find.text('Asha: 1 service, ₹800. It has not been saved.'), findsOneWidget);
    await tap('Cancel');
    expect(find.byType(NewVisitScreen), findsOneWidget);
    expect(await tester.runAsync(stored), isNotNull);
    await back();
    await tap('Discard');
    expect(find.byType(NewVisitScreen), findsNothing);
    expect(await tester.runAsync(stored), isNull);
    expect(find.text('Unfinished bill'), findsNothing);
  });

  testWidgets('a new customer gets the name or number searched for', (tester) async {
    await openNewVisit(tester);
    await tester.enterText(find.byType(TextField).first, '90000 12345');
    await tester.pump();
    await tester.tap(find.text('New Customer'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Phone (Optional)'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '90000 12345'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Name *'), 'Chitra');
    await tester.tap(find.text('Create'));
    await settleApp(tester);
    expect(find.text('Step 2 of 3'), findsOneWidget);
    expect(find.text('Chitra'), findsOneWidget);
  });
}

final _service = Service(
    id: 1, categoryId: 1, name: 'Cut', defaultPrice: 200, categoryName: 'Hair', createdDate: billDate);
