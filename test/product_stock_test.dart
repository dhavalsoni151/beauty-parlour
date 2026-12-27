import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/product.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

final _dao = ProductDao();

Future<int> _add(String name, {int stock = 0, int low = 2, bool active = true}) => _dao.save(
    Product(
        name: name, cost: 80, price: 120, lowStock: low, isActive: active, createdDate: billDate),
    openingStock: stock);

Future<int> _left(int id) async => (await _dao.get(id))!.stock;

void main() {
  useTestDatabase();

  test('stock is the sum of its history', () async {
    final id = await _add('Shampoo', stock: 5);
    await _dao.changeStock(id, StockChangeType.bought, 10, note: 'From the market');
    await _dao.changeStock(id, StockChangeType.used, -3);
    await _dao.countStock(id, 11, note: 'One was missing');
    expect(await _left(id), 11);
    expect([for (final c in await _dao.getHistory(id)) (c.type, c.quantity, c.left)], [
      (StockChangeType.counted, -1, 11),
      (StockChangeType.used, -3, 12),
      (StockChangeType.bought, 10, 15),
      (StockChangeType.opening, 5, 5),
    ]);
  });

  test('no more can go out than there is', () async {
    final id = await _add('Shampoo', stock: 2);
    await expectLater(_dao.changeStock(id, StockChangeType.damaged, -3),
        throwsA(isA<InUseException>()));
    expect(await _left(id), 2);
  });

  test('changing details keeps the stock, and names are unique', () async {
    final id = await _add('Shampoo', stock: 5);
    await _add('Conditioner');
    await _dao.save(Product(id: id, name: 'Rose Shampoo', createdDate: billDate));
    expect(await _left(id), 5);
    expect((await _dao.getHistory(id)).length, 1);
    await expectLater(_dao.save(Product(id: id, name: 'conditioner', createdDate: billDate)),
        throwsA(isA<DuplicateException>()));
  });

  test('running low goes by each product in use', () async {
    await _add('Enough', stock: 3);
    await _add('Low', stock: 2);
    await _add('None', low: 0);
    await _add('Old', active: false);
    expect(await _dao.getCounts(), (all: 3, low: 2));
  });

  test('products are in a backup', () async {
    final id = await _add('Shampoo', stock: 5);
    final backup = await BackupService().exportAllData();
    await _dao.changeStock(id, StockChangeType.used, -5);
    await BackupService().importData(backup);
    expect(await _left(id), 5);
  });

  test('version 23 gets the new tables', () async {
    final customer = await addBillCustomer();
    var db = await AppDatabase.instance.database;
    await db.execute('PRAGMA foreign_keys = OFF');
    await db.execute('DROP TABLE stock_changes');
    await db.execute('DROP TABLE products');
    await db.execute('PRAGMA user_version = 23');
    await AppDatabase.instance.close();

    db = await AppDatabase.instance.database;
    expect((await CustomerDao().get(customer))!.name, 'Asha');
    expect(await _left(await _add('Shampoo', stock: 4)), 4);
  });

  testWidgets('from a new product to a warning on the home screen', (tester) async {
    await tester.runAsync(addParlourData);
    final settings = SettingsProvider();
    await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow'));
    await tester.runAsync(settings.loadSettings);
    await openWholeApp(tester, settings);
    expect(find.text('Products running low'), findsNothing);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));

    router.push('/product/new').ignore();
    await settleApp(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Name *'), 'Shampoo');
    await tester.enterText(find.widgetWithText(TextFormField, 'How Many You Have Now'), '5');
    await tester.tap(find.text('Save Product'));
    await settleApp(tester);
    expect(find.text('5 left'), findsOneWidget);

    await tester.tap(find.text('Take Out'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'How Many Went Out *'), '9');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Only 5 left'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'How Many Went Out *'), '4');
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(find.text('1 left'), findsOneWidget);
    expect(find.text('This product is running low.'), findsOneWidget);
    expect(find.text('-4'), findsOneWidget);

    router.go('/customers');
    await settleApp(tester);
    router.go('/');
    await settleApp(tester);
    await tester.scrollUntilVisible(find.text('Products running low'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Products running low'), findsOneWidget);
  });
}
