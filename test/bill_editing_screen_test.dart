import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/core/providers/category_provider.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/dashboard_provider.dart';
import 'package:beauty_parlour/core/providers/package_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:beauty_parlour/features/visits/visit_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

void main() {
  useTestDatabase();

  Future<void> settle(WidgetTester tester, {Finder? until}) async {
    for (var i = 0; i < 300; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
      await tester.pump(const Duration(milliseconds: 50));
      if (i >= 20 && (until == null || until.evaluate().isNotEmpty)) return;
    }
  }

  Future<void> openBill(WidgetTester tester, int id) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final router = GoRouter(initialLocation: '/visit/$id', routes: [
      GoRoute(path: '/visit/:id', builder: (_, s) => VisitDetailScreen(visitId: id)),
      GoRoute(path: '/new-visit', builder: (_, s) => NewVisitScreen(editVisitId: id)),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => CustomerProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => ServiceProvider()),
        ChangeNotifierProvider(create: (_) => VisitProvider()),
        ChangeNotifierProvider(create: (_) => AppointmentProvider()),
        ChangeNotifierProvider(create: (_) => PackageProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await settle(tester, until: find.text('Bill #$id'));
  }

  Future<Visit> stored(WidgetTester tester, int id) async =>
      (await tester.runAsync(() => VisitDao().get(id)))!;

  Future<void> openPaymentStep(WidgetTester tester,
      {String? discount, bool percent = false}) async {
    // The services step only shows the bill when the parlour has a service.
    await tester.runAsync(() async {
      final categoryId = await CategoryDao()
          .insert(Category(name: 'Hair', createdDate: billDate));
      await ServiceDao().insert(Service(
          categoryId: categoryId, name: 'Cut', defaultPrice: 1000, createdDate: billDate));
    });
    await tester.tap(find.byTooltip('Edit visit'));
    final proceed = find.text('Proceed to Payment →');
    await settle(tester, until: proceed);
    if (discount != null) {
      if (percent) {
        await tester.tap(find.text('%'));
        await tester.pump();
      }
      await tester.enterText(
          find.widgetWithText(TextField, percent ? '0%' : '₹0'), discount);
      await tester.pump();
    }
    await tester.tap(proceed);
    await settle(tester);
  }

  testWidgets('saving an edit keeps the notes', (tester) async {
    final id = (await tester.runAsync(() => addBill(paid: 400, notes: 'Allergic to wax')))!;
    await openBill(tester, id);
    await openPaymentStep(tester);
    await tester.tap(find.text('Update Bill'));
    await settle(tester, until: find.text('Bill #$id'));

    final visit = await stored(tester, id);
    expect(visit.notes, 'Allergic to wax');
    expect(visit.pendingAmount, 600);
    final db = await tester.runAsync(() => AppDatabase.instance.database);
    final row = await tester.runAsync(() => db!.query('visits', where: 'id = $id'));
    expect(row!.single['updated_date'], isNotNull, reason: 'the edit must have been saved');
  });

  testWidgets('a total below the amount paid shows a message and is not saved', (tester) async {
    final id = (await tester.runAsync(() => addBill(paid: 400)))!;
    await openBill(tester, id);
    await openPaymentStep(tester, discount: '700');
    await tester.tap(find.text('Update Bill'));
    await settle(tester, until: find.byType(SnackBar));

    expect(find.textContaining('₹400 has already been paid'), findsOneWidget);
    expect(find.text('Update Bill'), findsOneWidget);
    final visit = await stored(tester, id);
    expect([visit.finalTotal, visit.totalPaid, visit.discountAmount], [1000, 400, 0]);
  });

  testWidgets('a written-off bill must be reversed before it can be edited', (tester) async {
    final id = (await tester.runAsync(() async {
      final id = await addBill(paid: 400);
      await VisitProvider().writeOffVisit(
          id, WriteOff(visitId: id, amount: 600, writeOffDate: billDate, reason: 'x'), 0);
      return id;
    }))!;
    await openBill(tester, id);

    await tester.tap(find.byTooltip('Edit visit'));
    await settle(tester);
    expect(find.text(VisitDao.writtenOffMessage), findsOneWidget);
    expect(find.text('Edit Visit'), findsNothing);

    await tester.tap(find.text('Reverse Write-Off'));
    await settle(tester);
    expect(find.text('₹600 will be pending on this bill again.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect((await stored(tester, id)).paymentStatus, PaymentStatus.writtenOff);

    await tester.tap(find.text('Reverse Write-Off'));
    await settle(tester);
    await tester.tap(find.text('Reverse'));
    await settle(tester, until: find.text('Receive Payment'));

    expect(find.text('Receive Payment'), findsOneWidget);
    expect(find.text('Reverse Write-Off'), findsNothing);
    expect((await stored(tester, id)).pendingAmount, 600);
  });

  testWidgets('a percentage discount is saved with a whole-rupee total', (tester) async {
    final id = (await tester.runAsync(() => addBill(total: 333)))!;
    await openBill(tester, id);
    await openPaymentStep(tester, discount: '10', percent: true);
    await tester.tap(find.text('Update Bill'));
    await settle(tester, until: find.text('Bill #$id'));

    final visit = await stored(tester, id);
    expect([visit.discountValue, visit.discountAmount, visit.finalTotal, visit.pendingAmount],
        [10, 33, 300, 300]);
  });

  testWidgets('a discount above the bill is reduced to the bill', (tester) async {
    final id = (await tester.runAsync(addBill))!;
    await openBill(tester, id);
    await openPaymentStep(tester, discount: '5000');
    await tester.tap(find.text('Update Bill'));
    await settle(tester, until: find.text('Bill #$id'));

    final visit = await stored(tester, id);
    expect([visit.discountValue, visit.discountAmount, visit.finalTotal], [1000, 1000, 0]);
  });

  testWidgets('editing an old bill paid with paise saves and stays settled', (tester) async {
    final id = (await tester.runAsync(() => addBill(total: 299.4, paid: 299.4)))!;
    await openBill(tester, id);
    await openPaymentStep(tester);
    await tester.tap(find.text('Update Bill'));
    await settle(tester, until: find.text('Bill #$id'));

    expect(find.text('Bill #$id'), findsOneWidget);
    final visit = await stored(tester, id);
    expect([visit.finalTotal, visit.pendingAmount, visit.paymentStatus],
        [299.4, 0, PaymentStatus.paid]);
  });

  for (final paid in [100.0, 299.0]) {
    testWidgets('an old balance of ₹${(299.4 - paid).toStringAsFixed(2)} can be cleared',
        (tester) async {
      final id = (await tester.runAsync(() => addBill(total: 299.4, paid: paid)))!;
      await openBill(tester, id);
      await tester.tap(find.text('Receive Payment'));
      await settle(tester);
      await tester.tap(find.text('Confirm'));
      await settle(tester, until: find.text('Bill #$id'));

      final visit = await stored(tester, id);
      expect([visit.pendingAmount, visit.paymentStatus], [0, PaymentStatus.paid]);
      expect(visit.totalPaid, closeTo(299.4, 1e-9));
    });
  }
}
