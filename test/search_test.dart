import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/features/search/search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

Future<int> _customer(String name, {String? phone, bool active = true}) => CustomerDao()
    .insert(Customer(name: name, phone: phone, isActive: active, createdDate: billDate));

void main() {
  useTestDatabase();

  test('customers, bills and services are found', () async {
    await addParlourData();
    final meena = await _customer('Meena 100%', phone: '+91 98765-43210');
    await _customer('Old Meena', active: false);
    final first = await addBill(customerId: meena);
    final cancelled = await addBill(customerId: meena, date: '2026-01-16T10:00:00.000');
    await VisitDao().cancelVisit(cancelled, 'Test');
    final other = await addBill(customerId: 1, date: '2026-01-14T10:00:00.000');

    Future<(List<String>, List<int?>, List<String>)> find(String text) async {
      final r = await SearchDao().search(text);
      return (
        [for (final c in r.customers) c.name],
        [for (final v in r.bills) v.id],
        [for (final s in r.services) s.name],
      );
    }

    void expectFound((List<String>, List<int?>, List<String>) found, List<String> customers,
        List<int?> bills, List<String> services) {
      expect(found.$1, customers);
      expect(found.$2, bills);
      expect(found.$3, services);
    }

    expectFound(await find(' meena '), ['Meena 100%', 'Old Meena'], [cancelled, first], []);
    expectFound(await find('98765 43210'), ['Meena 100%'], [cancelled, first], []);
    // Every bill in the test has a Cut.
    expectFound(await find('cut'), [], [cancelled, first, other], ['Cut']);
    expectFound(await find('#$other'), [], [other], []);
    expectFound(await find('0%'), ['Meena 100%'], [cancelled, first], []);
    expectFound(await find('_'), [], [], []);
    expectFound(await find('  '), [], [], []);
    // The services of a category are found by its name.
    expect((await find('hair')).$3, ['Colour', 'Cut']);
  });

  test('it stays fast with a large history', () async {
    await addParlourData();
    final db = await AppDatabase.instance.database;
    const numbers = 'WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 20000)';
    await db.execute('''
      INSERT INTO customers (name, phone, created_date)
      $numbers SELECT 'Customer ' || i, 9000000000 + i, '$billDate' FROM n WHERE i <= 3000''');
    await db.execute('''
      INSERT INTO visits (customer_id, visit_date, subtotal, final_total, created_date)
      $numbers SELECT 3 + i % 3000, DATETIME('2020-01-01', '+' || i || ' hours'), 1, 1, '$billDate'
      FROM n''');
    for (final name in ['Facial', 'Waxing', 'Threading']) {
      await db.execute('''
        INSERT INTO visit_services (visit_id, category_name_snapshot, service_name_snapshot,
          price, quantity, total) SELECT id, 'Skin', '$name', 1, 1, 1 FROM visits''');
    }
    final watch = Stopwatch()..start();
    expect((await SearchDao().search('wax')).bills, hasLength(SearchDao.limit + 1));
    expect((await SearchDao().search('nothing like this')).bills, isEmpty);
    // Far above what it takes, so a busy computer doesn't fail the test.
    expect(watch.elapsedMilliseconds, lessThan(1500));
    printOnFailure('Both searches took ${watch.elapsedMilliseconds} ms');
  });

  testWidgets('results are grouped, and follow what is typed', (tester) async {
    await tester.runAsync(() async {
      await addParlourData();
      await addBill(customerId: 1);
    });
    await openScreen(tester, const SearchScreen());
    expect(find.text('Search Everything'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'asha');
    await settleApp(tester);
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('Bills'), findsOneWidget);
    expect(find.text('Services'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await settleApp(tester);
    expect(find.text('Nothing Found'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear'));
    await settleApp(tester);
    expect(find.text('Search Everything'), findsOneWidget);

    await tester.runAsync(() async {
      final db = await AppDatabase.instance.database;
      await db.execute('ALTER TABLE services RENAME TO hidden');
    });
    await tester.enterText(find.byType(TextField), 'cut');
    await settleApp(tester);
    expect(find.text('Could Not Load'), findsOneWidget);
  });
}
