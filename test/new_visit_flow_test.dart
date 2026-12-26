import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/new_visit.dart';
import 'support/test_database.dart';

void main() {
  useTestDatabase();

  Future<Visit> savedVisit(WidgetTester tester) async => (await tester.runAsync(() async {
        final rows = await (await AppDatabase.instance.database).query('visits');
        return (await VisitDao().get(rows.single['id'] as int))!;
      }))!;

  testWidgets('a bill with a changed price, a discount and part payment', (tester) async {
    await openNewVisit(tester);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cut'));
    await tester.tap(find.text('Colour').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '800').first, '900');
    await tester.pump();
    await tester.tap(find.text('%'));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, '0%'), '10');
    await tester.pump();
    expect(find.text('₹990'), findsOneWidget);

    await tester.tap(find.text('Proceed to Payment →'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UPI'));
    await tester.enterText(find.widgetWithText(TextField, 'Amount Paid'), '400');
    await tester.pump();
    expect(find.text('Pending: ₹590'), findsOneWidget);
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    expect(find.text('Visit Saved!'), findsOneWidget);

    final visit = await savedVisit(tester);
    expect(
        [visit.subtotal, visit.discountValue, visit.discountAmount, visit.finalTotal],
        [1100, 10, 110, 990]);
    expect([visit.totalPaid, visit.pendingAmount, visit.paymentStatus],
        [400, 590, PaymentStatus.partiallyPaid]);
    expect([for (final s in visit.services) (s.serviceNameSnapshot, s.categoryNameSnapshot, s.price)],
        [('Cut', 'Hair', 200.0), ('Colour', 'Hair', 900.0)]);
    expect([for (final p in visit.payments) (p.amount, p.paymentMethod)], [(400, PaymentMethod.upi)]);
  });

  testWidgets('a bill with a package and another service', (tester) async {
    await openNewVisit(tester, package: true);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add Package'));
    await settleApp(tester);
    await tester.tap(find.text('Bridal'));
    await settleApp(tester);
    expect(find.text('Cut (Package)'), findsOneWidget);
    await tester.tap(find.text('Facial').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proceed to Payment →'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full'));
    await tester.pump();
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);

    final visit = await savedVisit(tester);
    expect([visit.finalTotal, visit.totalPaid, visit.paymentStatus], [1150, 1150, PaymentStatus.paid]);
    expect([
      visit.packageNameSnapshot,
      visit.packageNormalTotal,
      visit.packagePrice,
      visit.packageDiscount,
    ], ['Bridal', 1000, 850, 150]);
    expect([for (final s in visit.services) (s.serviceNameSnapshot, s.price, s.isPackageItem, s.normalPriceSnapshot)], [
      ('Cut', 150.0, true, 200.0),
      ('Colour', 700.0, true, 800.0),
      ('Facial', 300.0, false, null),
    ]);
  });

  testWidgets('tapping a package service removes the whole package', (tester) async {
    await openNewVisit(tester, package: true);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add Package'));
    await settleApp(tester);
    await tester.tap(find.text('Bridal'));
    await settleApp(tester);
    await tester.tap(find.text('Cut'));
    await tester.pumpAndSettle();
    expect(find.text('Bill Summary'), findsNothing);
  });

  testWidgets('going back keeps the bill, and the customer can be changed', (tester) async {
    await openNewVisit(tester);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cut'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '₹0'), '50');
    await tester.pump();
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'bin');
    await tester.pump();
    expect(find.text('Asha'), findsNothing);
    await tester.tap(find.text('Bina'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '50'), findsOneWidget);
    await tester.tap(find.text('Proceed to Payment →'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);

    final visit = await savedVisit(tester);
    expect([visit.customerName, visit.finalTotal, visit.pendingAmount, visit.paymentStatus],
        ['Bina', 150, 150, PaymentStatus.pending]);
    expect(visit.payments, isEmpty);
  });

  testWidgets('a service can be added while billing, but not twice', (tester) async {
    await openNewVisit(tester);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    Future<void> add(String name) async {
      await tester.enterText(find.widgetWithText(TextFormField, 'Service Name *'), name);
      await tester.enterText(find.widgetWithText(TextFormField, 'Default Price (₹) *'), '250');
      await tester.tap(find.text('Add'));
      await settleApp(tester);
    }

    await tester.tap(find.byTooltip('Add New Service'));
    await settleApp(tester);
    expect(find.text('Description (Optional)'), findsNothing);
    await add('cut');
    expect(find.textContaining('already exists'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await add('Waxing');
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Waxing'), findsOneWidget);
  });
}
