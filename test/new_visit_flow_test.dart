import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/settings/settings_screen.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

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
    await chooseService(tester, 'Cut');
    await chooseService(tester, 'Colour');
    await tester.enterText(find.widgetWithText(TextField, '800'), '900');
    await tester.pump();
    expect(find.text('₹1,100'), findsOneWidget);
    await continueToPayment(tester);
    await enterDiscount(tester, '10', percent: true);
    expect(find.text('₹990'), findsOneWidget);
    await tester.tap(find.text('UPI'));
    await tester.enterText(find.widgetWithText(TextField, 'Amount Received'), '400');
    await tester.pump();
    expect(find.text('Partly paid, ₹590 still to pay'), findsOneWidget);
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    expect(find.text('Bill Saved'), findsOneWidget);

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

  testWidgets('with UPI the amount stays above the code, and the button at the edge', (tester) async {
    await openNewVisit(tester);
    await tester.runAsync(() => tester
        .element(find.byType(NewVisitScreen))
        .read<SettingsProvider>()
        .updateSetting('upi_id', 'glow@example'));
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await chooseService(tester, 'Cut');
    await continueToPayment(tester);
    await tester.tap(find.text('UPI'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.widgetWithText(TextField, 'Amount Received')).dy,
        lessThan(tester.getTopLeft(find.text('Scan to Pay')).dy));
    final screen = tester.getSize(find.byType(NewVisitScreen)).width;
    expect(tester.getTopRight(find.widgetWithText(ElevatedButton, 'Save Bill')).dx, screen - 16);
  });

  testWidgets('a bill paid part in cash and part by UPI', (tester) async {
    await openNewVisit(tester);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await chooseService(tester, 'Colour');
    await continueToPayment(tester);
    expect(find.text('Add Another Payment Method'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Amount Received'), '300');
    await tester.pump();

    // Added, removed and added again.
    await tester.tap(find.text('Add Another Payment Method'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'UPI Amount'), '900');
    await tester.pump();
    expect(find.widgetWithText(TextField, '500'), findsOneWidget);
    expect(find.text('Only ₹500 is left to pay.'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove This Payment'));
    await tester.pumpAndSettle();
    expect(find.text('Partly paid, ₹500 still to pay'), findsOneWidget);
    await tester.tap(find.text('Add Another Payment Method'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rest ₹500'));
    await tester.pump();
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);

    final visit = await savedVisit(tester);
    expect([visit.totalPaid, visit.pendingAmount, visit.paymentStatus], [800, 0, PaymentStatus.paid]);
    expect({for (final p in visit.payments) p.paymentMethod: p.amount},
        {PaymentMethod.cash: 300, PaymentMethod.upi: 500});
  });

  testWidgets('the default payment method is set in Settings and used for a bill', (tester) async {
    await tester.runAsync(addParlourData);
    await openScreen(
        tester,
        Builder(
            builder: (context) => TextButton(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute<void>(builder: (_) => const NewVisitScreen())),
                onLongPress: () => Navigator.push(context,
                    MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
                child: const Text('Open'))));
    await tester.longPress(find.text('Open'));
    await settleApp(tester);
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Card').last);
    await settleApp(tester);
    expect((await tester.runAsync(SettingsDao().getSettings))!['default_payment_method'], 'CARD');
    await tester.pageBack();
    await settleApp(tester);

    await tester.tap(find.text('Open'));
    await settleApp(tester);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await chooseService(tester, 'Cut');
    await continueToPayment(tester);
    await tester.tap(find.textContaining('Full '));
    await tester.pump();
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    expect((await savedVisit(tester)).payments.single.paymentMethod, PaymentMethod.card);
  });

  testWidgets('a bill with a package and another service', (tester) async {
    await openNewVisit(tester, package: true);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Package'));
    await settleApp(tester);
    await tester.tap(find.text('Bridal'));
    await settleApp(tester);
    expect(find.text('In the package'), findsNWidgets(2));
    expect(find.text('₹850 instead of ₹1,000'), findsOneWidget);
    await chooseService(tester, 'Facial');
    await continueToPayment(tester);
    await tester.tap(find.textContaining('Full '));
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
    await tester.tap(find.text('Package'));
    await settleApp(tester);
    await tester.tap(find.text('Bridal'));
    await settleApp(tester);
    expect(find.text('Bridal'), findsOneWidget);
    await chooseService(tester, 'Cut');
    expect(find.text('Bridal'), findsNothing);
    expect(find.text('0 services'), findsOneWidget);
  });

  testWidgets('going back keeps the bill, and the customer can be changed', (tester) async {
    await openNewVisit(tester);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    await chooseService(tester, 'Cut');
    await continueToPayment(tester);
    await enterDiscount(tester, '50');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'bin');
    await tester.pump();
    expect(find.text('Asha'), findsNothing);
    await tester.tap(find.text('Bina'));
    await tester.pumpAndSettle();
    expect(find.text('₹150'), findsOneWidget);
    await continueToPayment(tester);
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

    await tester.tap(find.text('Add New Service'));
    await settleApp(tester);
    expect(find.text('Description (Optional)'), findsNothing);
    await add('cut');
    expect(find.textContaining('already exists'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await add('Waxing');
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pumpAndSettle();
    expect(find.text('Waxing'), findsOneWidget);
  });

  group('repeating the last visit', () {
    /// Bills Cut twice, Facial and a package's Colour to Asha, with a discount.
    /// Older and cancelled visits are entered after it, and Facial is no longer
    /// offered.
    Future<void> addEarlierVisits() async {
      await addParlourData();
      VisitService line(int id, String name, {int quantity = 1, bool package = false}) =>
          VisitService(
              visitId: 0,
              serviceId: id,
              categoryNameSnapshot: '',
              serviceNameSnapshot: name,
              price: 10,
              quantity: quantity,
              total: 10.0 * quantity,
              isPackageItem: package);
      Future<int> visit(String date, List<VisitService> lines) => VisitDao().insertVisit(
          Visit(
              customerId: 1,
              visitDate: date,
              subtotal: 50,
              discountType: DiscountType.fixed,
              discountValue: 5,
              discountAmount: 5,
              finalTotal: 45,
              totalPaid: 0,
              pendingAmount: 45,
              paymentStatus: PaymentStatus.pending,
              createdDate: date),
          lines,
          const []);
      await visit('2026-02-01', [
        line(1, 'Cut', quantity: 2),
        line(2, 'Colour', package: true),
        line(3, 'Facial'),
      ]);
      await visit('2026-01-01', [line(3, 'Facial')]);
      await VisitDao().cancelVisit(await visit('2026-03-01', [line(3, 'Facial')]), 'Mistake');
      final facial = (await ServiceDao().get(3))!;
      await ServiceDao().update(facial.copyWith(isActive: false));
    }

    Future<void> expectRepeated(WidgetTester tester) async {
      expect(find.text('Left out because no longer offered: Facial'), findsOneWidget);
      expect(find.text('Repeat Last'), findsNothing);
      await continueToPayment(tester);
      await tester.tap(find.text('Save Bill'));
      await settleApp(tester);
      final visit = await tester.runAsync(() => VisitDao().get(4));
      expect([for (final s in visit!.services) (s.serviceNameSnapshot, s.price, s.quantity)],
          [('Cut', 200.0, 2), ('Colour', 800.0, 1)]);
      expect([visit.finalTotal, visit.discountAmount, visit.totalPaid, visit.hasPackage],
          [1200, 0, 0, false]);
    }

    testWidgets('uses the current prices and leaves out the rest', (tester) async {
      await tester.runAsync(addEarlierVisits);
      await openScreen(tester, const NewVisitScreen());
      await tester.tap(find.text('Bina'));
      await settleApp(tester);
      expect(find.text('Repeat Last'), findsNothing);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Asha'));
      await settleApp(tester);
      await tester.tap(find.text('Repeat Last'));
      await tester.pump();
      await expectRepeated(tester);
    });

    testWidgets('can start from the profile', (tester) async {
      await tester.runAsync(addEarlierVisits);
      await openScreen(
          tester, const NewVisitScreen(preselectedCustomerId: 1, repeatLastVisit: true));
      await expectRepeated(tester);
    });
  });
}
