import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/package_models.dart';
import 'package:beauty_parlour/core/providers/category_provider.dart';
import 'package:beauty_parlour/core/providers/package_provider.dart';
import 'package:beauty_parlour/features/packages/package_form_screen.dart';
import 'package:beauty_parlour/features/packages/packages_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

PackageService line(double normal, {double amount = 0, int? serviceId}) => PackageService(
      packageId: 0,
      serviceId: serviceId,
      categoryNameSnapshot: 'Hair',
      serviceNameSnapshot: 'Cut',
      normalPrice: normal,
      packageServiceAmount: amount,
    );

void main() {
  useTestDatabase();

  group('sharing a package price', () {
    test('follows the normal prices and always adds up', () {
      expect(sharePackagePrice(900, [line(200), line(800)]), [180, 720]);
      expect(sharePackagePrice(100, [line(1), line(1), line(1)]), [33, 34, 33]);
      expect(sharePackagePrice(100, [line(0), line(0)]), [50, 50]);
      for (final price in [1.0, 7.0, 999.0]) {
        final amounts = sharePackagePrice(price, [line(150), line(0), line(333), line(20)]);
        expect(amounts.fold(0.0, (a, b) => a + b), price);
        expect(amounts.every((a) => a >= 0), isTrue);
      }
    });
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final router = GoRouter(initialLocation: '/form', routes: [
      GoRoute(path: '/', builder: (_, _) => const Text('left'), routes: [
        GoRoute(path: 'form', builder: (_, _) => screen),
      ]),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => ServiceProvider()),
        ChangeNotifierProvider(create: (_) => PackageProvider()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await settle(tester);
  }

  Future<int> addService(String name, double price, {bool active = true}) async {
    final category = (await CategoryDao().getAll()).firstOrNull?.id ??
        await CategoryDao().insert(Category(name: 'Hair', createdDate: billDate));
    return ServiceDao().insert(Service(
        categoryId: category, name: name, defaultPrice: price, isActive: active, createdDate: billDate));
  }

  Future<List<Package>?> saved(WidgetTester tester) => tester.runAsync(PackageDao().getAll);

  testWidgets('a package is saved only when its service amounts match its price', (tester) async {
    await tester.runAsync(() async {
      await addService('Cut', 200);
      await addService('Colour', 800);
    });
    await open(tester, const PackageFormScreen());
    await tester.enterText(find.widgetWithText(TextFormField, 'Package Name *'), 'Bridal');
    await tester.enterText(find.widgetWithText(TextFormField, 'Package Price (₹) *'), '900');
    await tester.tap(find.text('Cut'));
    await tester.tap(find.text('Colour'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save Package'));
    await settle(tester);
    expect(find.textContaining('₹100 more than the package price'), findsWidgets);
    expect(await saved(tester), isEmpty);

    await tester.tap(find.text('Share Price Between Services'));
    await tester.pumpAndSettle();
    expect(find.text('180'), findsOneWidget);
    expect(find.text('720'), findsOneWidget);
    expect(find.text('Share Price Between Services'), findsNothing);

    await tester.tap(find.text('Save Package'));
    await settle(tester);
    final package = (await saved(tester))!.single;
    expect(package.services.map((s) => s.packageServiceAmount), [180, 720]);
    expect(package.priceMatchesServices, isTrue);
  });

  Future<int> addMismatch({bool active = true}) async {
    final service = await addService('Cut', 200, active: active);
    return PackageDao().insert(Package(
      name: 'Old Offer',
      packagePrice: 100,
      startDate: '2026-01-01',
      expiryDate: '2026-12-31',
      createdDate: billDate,
      services: [line(200, amount: 150, serviceId: service)],
    ));
  }

  testWidgets('the list points out an older package that does not match', (tester) async {
    await tester.runAsync(addMismatch);
    await open(tester, const PackagesScreen());
    expect(find.textContaining('Bills charge ₹150'), findsOneWidget);
  });

  testWidgets('an inactive service in the package can still be seen and removed', (tester) async {
    final id = await tester.runAsync(() => addMismatch(active: false));
    await open(tester, PackageFormScreen(packageId: id));
    expect(find.text('Cut'), findsOneWidget);
    await tester.tap(find.text('Cut'));
    await tester.pumpAndSettle();
    expect(find.text('Service Amounts Total'), findsNothing);
  });
}
