import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/package_models.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/core/providers/category_provider.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/dashboard_provider.dart';
import 'package:beauty_parlour/core/providers/expense_provider.dart';
import 'package:beauty_parlour/core/providers/package_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'bills.dart';

/// Lets database work and animations finish.
Future<void> settleApp(WidgetTester tester) async {
  for (var i = 0; i < 25; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// As when another app was opened and closed again.
Future<void> leaveAndComeBack(WidgetTester tester) async {
  const leaving = [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ];
  for (final state in [...leaving, ...leaving.reversed.skip(1), AppLifecycleState.resumed]) {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }
  await settleApp(tester);
}

/// Shows [screen] with every provider it may need.
Future<void> openScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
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
      ChangeNotifierProvider(create: (_) => ExpenseProvider()),
    ],
    child: MaterialApp(home: screen),
  ));
  await settleApp(tester);
}

/// Adds customers Asha and Bina, the services Cut (200) and Colour (800, a
/// favourite) under Hair and Facial (300) under Skin, and with [package] a
/// Bridal package of the first two for 850.
Future<void> addParlourData({bool package = false}) async {
  for (final name in ['Asha', 'Bina']) {
    await CustomerDao().insert(Customer(name: name, createdDate: billDate));
  }
  final hair = await CategoryDao().insert(Category(name: 'Hair', createdDate: billDate));
  final skin = await CategoryDao().insert(Category(name: 'Skin', createdDate: billDate));
  Future<PackageService> service(int category, String name, double price, double amount) async =>
      PackageService(
        packageId: 0,
        serviceId: await ServiceDao().insert(Service(
            categoryId: category,
            name: name,
            defaultPrice: price,
            isFavorite: name == 'Colour',
            createdDate: billDate)),
        categoryId: category,
        categoryNameSnapshot: 'Hair',
        serviceNameSnapshot: name,
        normalPrice: price,
        packageServiceAmount: amount,
      );
  final services = [
    await service(hair, 'Cut', 200, 150),
    await service(hair, 'Colour', 800, 700),
  ];
  await service(skin, 'Facial', 300, 0);
  if (package) {
    await PackageDao().insert(Package(
      name: 'Bridal',
      packagePrice: 850,
      startDate: '2020-01-01',
      expiryDate: '2099-12-31',
      createdDate: billDate,
      services: services,
    ));
  }
}

Future<void> openNewVisit(WidgetTester tester, {bool package = false}) async {
  await tester.runAsync(() => addParlourData(package: package));
  await openScreen(tester, const NewVisitScreen());
}

/// Taps [name] on the services step, among all services.
Future<void> chooseService(WidgetTester tester, String name) async {
  await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

/// Goes from the services to the payment.
Future<void> continueToPayment(WidgetTester tester) async {
  await tester.tap(find.text('Continue'));
  await tester.pumpAndSettle();
}

/// Types a discount on the payment step.
Future<void> enterDiscount(WidgetTester tester, String value, {bool percent = false}) async {
  await tester.tap(find.text('Discount'));
  await tester.pumpAndSettle();
  if (percent) {
    await tester.tap(find.text('Percent'));
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.widgetWithText(TextField, 'Discount'), value);
  await tester.pump();
  await tester.tap(find.text('Done'));
  await tester.pumpAndSettle();
}
