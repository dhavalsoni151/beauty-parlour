import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/services/record_import.dart';
import 'package:beauty_parlour/core/services/starter_services.dart';
import 'package:beauty_parlour/features/services/starter_services_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

StarterService _find(String name, {String? type}) =>
    starterServices.firstWhere((s) => s.name == name && s.type == type);

void main() {
  useTestDatabase();

  test('the list names every service once', () {
    final keys = {for (final s in starterServices) serviceKey(s.category, s.type, s.name)};
    expect(keys, hasLength(starterServices.length));
    for (final s in starterServices) {
      expect(s.name.trim(), s.name);
    }
  });

  test('only priced services are added, and never twice', () async {
    final hair = await CategoryDao().insert(Category(name: 'hair', createdDate: billDate));
    await ServiceDao().insert(
        Service(categoryId: hair, name: 'HAIRCUT', defaultPrice: 99, createdDate: billDate));
    expect(await missingStarterServices(), isNot(contains(_find('Haircut'))));
    final prices = {
      _find('Haircut'): 250.0,
      _find('Hair Spa'): 800.0,
      _find('Full Arms', type: 'Rica Wax'): 400.0,
      _find('Full Arms', type: 'Normal Wax'): 200.0,
    };
    expect(await addStarterServices(prices), 3);
    expect(await addStarterServices(prices), 0);
    expect({
      for (final s in await ServiceDao().getServices())
        (s.categoryName, s.serviceTypeName, s.name, s.defaultPrice),
    }, {
      ('hair', null, 'HAIRCUT', 99.0),
      ('hair', null, 'Hair Spa', 800.0),
      ('Waxing', 'Rica Wax', 'Full Arms', 400.0),
      ('Waxing', 'Normal Wax', 'Full Arms', 200.0),
    });
  });

  test('all are added or none', () async {
    final db = await AppDatabase.instance.database;
    await db.execute("CREATE TRIGGER t BEFORE INSERT ON services WHEN NEW.name = 'Hair Spa' "
        "BEGIN SELECT RAISE(ABORT, 'full'); END");
    await expectLater(
        addStarterServices({_find('Haircut'): 1, _find('Hair Spa'): 2}), throwsA(anything));
    expect(await CategoryDao().getAll(), isEmpty);
    expect(await ServiceDao().getServices(), isEmpty);
  });

  testWidgets('prices are typed, kept while scrolling, and saved', (tester) async {
    await openScreen(tester, const StarterServicesScreen());
    expect(find.text('Enter a Price to Add'), findsOneWidget);
    expect(find.text('Threading'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), '50');
    await tester.enterText(find.byType(TextFormField).at(1), '30');
    await tester.enterText(find.byType(TextFormField).at(2), '0');
    await tester.pump();
    expect(find.text('Add 2 Services'), findsOneWidget);

    await tester.fling(find.byType(ListView), const Offset(0, -3000), 3000);
    await settleApp(tester);
    expect(find.text('Bridal Mehndi'), findsOneWidget);
    await tester.fling(find.byType(ListView), const Offset(0, 5000), 5000);
    await settleApp(tester);
    expect(find.text('50'), findsOneWidget);

    // Back asks before the prices are lost.
    await tester.binding.handlePopRoute();
    await settleApp(tester);
    expect(find.text('Leave Without Adding?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settleApp(tester);

    await tester.tap(find.text('Add 2 Services'));
    await settleApp(tester);
    final saved = await tester.runAsync(() => ServiceDao().getServices());
    expect({for (final s in saved!) s.name: s.defaultPrice}, {'Eyebrows': 50, 'Upper Lip': 30});
    expect(tester.takeException(), isNull);
  });
}
