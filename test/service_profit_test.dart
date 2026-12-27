import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/product.dart';
import 'package:beauty_parlour/features/reports/service_profit_screen.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

final _dao = ProductDao();

Future<Service> _service(String name, double price) async {
  final categories = await CategoryDao().getAll();
  final category = categories.isNotEmpty
      ? categories.first.id!
      : await CategoryDao().insert(Category(name: 'Hair', createdDate: billDate));
  final id = await ServiceDao().insert(Service(
      categoryId: category, name: name, defaultPrice: price, createdDate: billDate));
  return (await ServiceDao().get(id))!;
}

Future<int> _product(String name, double cost, {int? id, double? size}) => _dao.save(
    Product(id: id, name: name, cost: cost, packSize: size, createdDate: billDate));

Future<int> _bill(int customer, List<Service> services) {
  final bill = BillDraft();
  for (final s in services) {
    bill.lines.add(BillLine(service: s, price: s.defaultPrice));
  }
  return VisitDao().insertVisit(
      bill.toVisit(customerId: customer, visitDate: billDate, createdDate: billDate),
      [for (final l in bill.lines) l.toVisitService(billDate)], const []);
}

Future<List<(Object?, Object?, Object?, Object?, Object?)>> _report() async => [
      for (final r in await ReportDao().getServiceProfit('2026-01-01', '2026-02-01'))
        (r['name'], r['quantity'], r['revenue'], r['cost'], r['unknown']),
    ];

void main() {
  useTestDatabase();

  test('a service costs its share of each pack', () async {
    final colour = await _service('Colour', 1000);
    final cut = await _service('Cut', 200);
    await _dao.setUse(colour.id!, await _product('Dye', 300, size: 60), 20); // 100
    await _dao.setUse(colour.id!, await _product('Gloves', 50), 0.5); // 25, in packs
    final customer = await addBillCustomer();
    await _bill(customer, [colour, cut]);
    await _bill(customer, [colour]);
    final cancelled = await _bill(customer, [cut]);
    await VisitDao().cancelVisit(cancelled, 'Mistake');
    expect(await _report(), [('Colour', 2, 2000, 250, 0), ('Cut', 1, 200, 0, 0)]);
    expect([for (final u in await _dao.getUsedBy(colour.id!)) u.product.amountLabel(u.amount)],
        ['20 ml', '0.5 packs']);
  });

  test('a bill keeps the cost it was saved with', () async {
    final colour = await _service('Colour', 1000);
    final dye = await _product('Dye', 300, size: 60);
    await _dao.setUse(colour.id!, dye, 20);
    final id = await _bill(await addBillCustomer(), [colour]);
    await _product('Dye', 600, id: dye, size: 60);
    await _dao.setUse(colour.id!, dye, 40);
    final bill = BillDraft.edit((await VisitDao().get(id))!);
    await VisitDao().updateVisit(
        bill.toVisit(
            customerId: bill.editing!.customerId, visitDate: billDate, createdDate: billDate),
        [for (final l in bill.lines) l.toVisitService(billDate)]);
    expect(await _report(), [('Colour', 1, 1000, 100, 0)]);
  });

  test('a use can be changed or removed, and goes with its service', () async {
    final colour = await _service('Colour', 1000);
    final dye = await _product('Dye', 300, size: 60);
    await _dao.setUse(colour.id!, dye, 20);
    await _dao.setUse(colour.id!, dye, 30);
    expect((await _dao.getUsedBy(colour.id!)).single.amount, 30);
    await _dao.setUse(colour.id!, dye, 0);
    expect(await _dao.getUsedBy(colour.id!), isEmpty);
    await _dao.setUse(colour.id!, dye, 20);
    await ServiceDao().delete(colour.id!);
    final db = await AppDatabase.instance.database;
    expect(await db.query('service_products'), isEmpty);
  });

  test('product use is in a backup, and version 26 gets it', () async {
    final colour = await _service('Colour', 1000);
    final dye = await _product('Dye', 300, size: 60);
    await _dao.setUse(colour.id!, dye, 20);
    final customer = await addBillCustomer();
    await _bill(customer, [colour]);
    await BackupService().importData(await BackupService().exportAllData());
    expect(await _report(), [('Colour', 1, 1000, 100, 0)]);
    expect((await _dao.getUsedBy(colour.id!)).single.product.packSize, 60);

    var db = await AppDatabase.instance.database;
    await db.execute('PRAGMA foreign_keys = OFF');
    await db.execute('DROP TABLE service_products');
    await db.execute('ALTER TABLE products DROP COLUMN pack_size');
    await db.execute('ALTER TABLE products DROP COLUMN unit');
    await db.execute('ALTER TABLE visit_services DROP COLUMN product_cost');
    await db.execute('PRAGMA user_version = 26');
    await AppDatabase.instance.close();
    db = await AppDatabase.instance.database;
    expect(await _report(), [('Colour', 1, 1000, 0, 1)]);
    await _dao.setUse(colour.id!, dye, 0.1);
    await _bill(customer, [colour]);
    expect(await _report(), [('Colour', 2, 2000, 30, 1)]);
  });

  testWidgets('the report says what is not included', (tester) async {
    await tester.runAsync(() async {
      final colour = await _service('Colour', 100);
      await _dao.setUse(colour.id!, await _product('Dye', 300), 0.5);
      await _bill(await addBillCustomer(), [colour]);
    });
    await tester.pumpWidget(const MaterialApp(
        home: ServiceProfitScreen(startDate: '2026-01-01', endDate: '2026-02-01')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rent, salaries, commission'), findsOneWidget);
    expect(find.text('- ₹50'), findsWidgets); // it costs more than it earns
  });
}
