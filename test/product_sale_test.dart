import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/product.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:beauty_parlour/shared/utils/bill_receipt.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

final _dao = ProductDao();

Future<Product> _add(String name, {double cost = 80, double price = 120, int stock = 5}) async {
  final id = await _dao.save(
      Product(name: name, cost: cost, price: price, createdDate: billDate),
      openingStock: stock);
  return (await _dao.get(id))!;
}

Future<int> _left(Product p) async => (await _dao.get(p.id!))!.stock;

Visit _visit(BillDraft bill, int customer, {String date = billDate}) =>
    bill.toVisit(customerId: customer, visitDate: date, createdDate: billDate);

Future<int> _save(BillDraft bill, int customer, {String date = billDate}) =>
    VisitDao().insertVisit(
        _visit(bill, customer, date: date),
        [for (final l in bill.lines) l.toVisitService(billDate)],
        bill.toPayments(date));

Future<void> _update(int id, void Function(BillDraft bill) change) async {
  final bill = BillDraft.edit((await VisitDao().get(id))!);
  change(bill);
  await VisitDao().updateVisit(_visit(bill, bill.editing!.customerId),
      [for (final l in bill.lines) l.toVisitService(billDate)]);
}

void main() {
  useTestDatabase();

  test('a bill takes stock out, and changing or cancelling it puts it right', () async {
    final customer = await addBillCustomer();
    final shampoo = await _add('Shampoo');
    final cream = await _add('Cream');
    final bill = BillDraft()
      ..toggle(billService(500))
      ..addProduct(shampoo)
      ..addProduct(shampoo)
      ..addProduct(cream);
    expect(bill.total, 860);
    expect(bill.servicesLabel, '1 service, 3 products');
    final id = await _save(bill, customer);
    expect((await _left(shampoo), await _left(cream)), (3, 4));

    // Saving it unchanged moves nothing.
    await _update(id, (_) {});
    expect((await _dao.getHistory(shampoo.id!)).length, 2);

    await _update(id, (b) {
      b.setQuantity(b.products.first, 3);
      b.setQuantity(b.products.last, 0);
    });
    expect((await _left(shampoo), await _left(cream)), (2, 5));
    expect((await VisitDao().get(id))!.finalTotal, 860);

    await VisitDao().cancelVisit(id, 'Wrong customer');
    expect((await _left(shampoo), await _left(cream)), (5, 5));
    expect([for (final c in await _dao.getHistory(shampoo.id!)) (c.type, c.quantity, c.visitId)], [
      (StockChangeType.returned, 3, id),
      (StockChangeType.sold, -1, id),
      (StockChangeType.sold, -2, id),
      (StockChangeType.opening, 5, null),
    ]);
  });

  test('a bill that fails to save leaves the stock alone', () async {
    final customer = await addBillCustomer();
    final shampoo = await _add('Shampoo');
    await failOn('INSERT ON stock_changes');
    await expectLater(_save(BillDraft()..addProduct(shampoo), customer), throwsA(anything));
    expect(await _left(shampoo), 5);
    expect(await VisitDao().getVisits(), isEmpty);
  });

  test('a bill can have only products, and keeps their old name and prices', () async {
    final customer = await addBillCustomer();
    final shampoo = await _add('Shampoo', stock: 0);
    final id = await _save(BillDraft()..addProduct(shampoo), customer);
    expect(await _left(shampoo), -1);
    await _dao.save(Product(
        id: shampoo.id, name: 'New Shampoo', cost: 100, price: 200, createdDate: billDate));

    final visit = (await VisitDao().get(id))!;
    expect((visit.products.single.name, visit.products.single.cost), ('Shampoo', 80));
    expect(BillDraft.edit(visit).total, 120);
    expect(billMessage(visit, 'Glow'), contains('🛍️ Shampoo — ₹120'));
    expect(await VisitDao().getServiceNames(customer), {
      id: ['Shampoo']
    });
    expect((await SearchDao().search('shampoo')).bills.single.id, id);
  });

  test('products are reported apart from services', () async {
    final customer = await addBillCustomer();
    final shampoo = await _add('Shampoo');
    await _save(
        BillDraft()
          ..toggle(billService(500))
          ..addProduct(shampoo)
          ..addProduct(shampoo),
        customer);
    final cancelled = await _save(BillDraft()..addProduct(shampoo), customer);
    await VisitDao().cancelVisit(cancelled, 'Mistake');

    const from = '2026-01-01', to = '2026-02-01';
    final sold = (await ReportDao().getProductSales(from, to)).single;
    expect((sold['name'], sold['quantity'], sold['revenue'], sold['cost']), ('Shampoo', 2, 240, 160));
    final stats = await ReportDao().getDashboardStats(from, to);
    expect((stats['net_sales'], stats['product_sales']), (740, 240));
    expect((await ReportDao().getTopServices(from, to)).single['revenue'], 500);
  });

  test('an unfinished bill keeps its products', () async {
    final shampoo = await _add('Shampoo');
    final bill = BillDraft()
      ..addProduct(shampoo)
      ..addProduct(shampoo);
    final again = BillDraft.fromJson(bill.toJson());
    expect((again.total, again.products.single.quantity), (240, 2));
  });

  test('products on bills are in a backup', () async {
    final id = await _save(BillDraft()..addProduct(await _add('Shampoo')), await addBillCustomer());
    final backup = await BackupService().exportAllData();
    await VisitDao().cancelVisit(id, 'Mistake');
    await BackupService().importData(backup);
    expect((await VisitDao().get(id))!.products.single.name, 'Shampoo');
    expect((await _dao.getAll()).single.stock, 4);
  });

  test('version 24 keeps its stock', () async {
    final shampoo = await _add('Shampoo');
    var db = await AppDatabase.instance.database;
    await db.execute('PRAGMA foreign_keys = OFF');
    await db.execute('DROP TABLE visit_products');
    await db.execute('DROP INDEX idx_stock_changes_visit');
    await db.execute('ALTER TABLE stock_changes DROP COLUMN visit_id');
    await db.execute('PRAGMA user_version = 24');
    await AppDatabase.instance.close();

    db = await AppDatabase.instance.database;
    expect(await _left(shampoo), 5);
    await _save(BillDraft()..addProduct(shampoo), await addBillCustomer());
    expect(await _left(shampoo), 4);
  });

  testWidgets('selling a product with a haircut', (tester) async {
    await tester.runAsync(() => _add('Shampoo', stock: 1));
    await openNewVisit(tester);
    await tester.tap(find.text('Asha'));
    await settleApp(tester);
    await chooseService(tester, 'Cut');
    await tester.ensureVisible(find.text('Product'));
    await tester.tap(find.text('Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shampoo'));
    await tester.pumpAndSettle();
    expect(find.text('1 service, 1 product'), findsOneWidget);
    await tester.tap(find.byTooltip('One More Shampoo'));
    await tester.pumpAndSettle();
    expect(find.text('The app has only 1 in stock'), findsOneWidget);
    await tester.tap(find.byTooltip('One Shampoo Fewer'));
    await tester.pumpAndSettle();
    await continueToPayment(tester);
    expect(find.text('₹320'), findsWidgets);
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    expect(find.text('Bill Saved'), findsOneWidget);
    await tester.runAsync(() async => expect((await _dao.getAll()).single.stock, 0));
  });
}
