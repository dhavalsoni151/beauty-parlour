import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/features/customers/customer_form_screen.dart';
import 'package:beauty_parlour/features/customers/customer_profile_screen.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

Future<int> _add(String name, {int? referredBy, String date = billDate, String? allergies}) =>
    CustomerDao().insert(Customer(
        name: name, referredBy: referredBy, allergies: allergies, createdDate: date));

/// Opens [screen] on top of another, so it can close itself after saving.
Future<void> _open(WidgetTester tester, Widget screen) => openScreen(
    tester,
    MaterialApp.router(
        routerConfig: GoRouter(initialLocation: '/form', routes: [
      GoRoute(
          path: '/',
          builder: (_, _) => const SizedBox(),
          routes: [GoRoute(path: 'form', builder: (_, _) => screen)]),
    ])));

void main() {
  useTestDatabase();

  test('referrals are counted in the period the new customer was added', () async {
    final asha = await _add('Asha');
    final bina = await _add('Bina', referredBy: asha);
    await _add('Chitra', referredBy: asha);
    await _add('Divya', referredBy: bina);
    await _add('Esha', referredBy: bina, date: '2026-02-01');
    final top = await ReportDao().getTopReferrers('2026-01-01', '2026-02-01');
    expect([for (final r in top) (r['name'], r['referred'])], [('Asha', 2), ('Bina', 1)]);
    expect(await CustomerDao().countReferred(bina), 2);
  });

  test('nobody can be referred by themselves', () async {
    final asha = (await CustomerDao().get(await _add('Asha')))!;
    await expectLater(CustomerDao().update(asha.copyWith(referredBy: asha.id)),
        throwsA(isA<SelfReferralException>()));
  });

  test('details are in a backup, in any order, and an upgrade adds them', () async {
    // The referrer has the higher id, so their row comes later.
    final asha = await _add('Asha', allergies: 'Ammonia');
    final bina = await _add('Bina');
    final dao = CustomerDao();
    await dao.update((await dao.get(asha))!
        .copyWith(referredBy: bina, skinType: 'Dry', hairFormula: '6N', preferences: 'Tea'));
    final file = jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;
    await BackupService().importData(file);
    final restored = (await dao.get(asha))!;
    expect([
      restored.allergies,
      restored.skinType,
      restored.hairFormula,
      restored.preferences,
      restored.referredBy
    ], ['Ammonia', 'Dry', '6N', 'Tea', bina]);

    final db = await AppDatabase.instance.database;
    for (final column in ['allergies', 'skin_type', 'hair_formula', 'preferences', 'referred_by']) {
      await db.execute('ALTER TABLE customers DROP COLUMN $column');
    }
    await db.execute('PRAGMA user_version = 14');
    await AppDatabase.instance.close();
    await dao.update((await dao.get(asha))!.copyWith(allergies: 'Latex'));
    expect((await dao.get(asha))!.allergies, 'Latex');
  });

  testWidgets('the form saves the details and never offers the customer as their own referrer',
      (tester) async {
    final asha = (await tester.runAsync(() async {
      await _add('Bina');
      return _add('Asha');
    }))!;
    await _open(tester, CustomerFormScreen(customerId: asha));
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Allergies, shown when billing'), 'Ammonia');
    await tester.tap(find.text('Not set'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oily').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Referred By (Optional)'));
    await settleApp(tester);
    expect(find.widgetWithText(ListTile, 'Asha'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'Bina'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Changes'));
    await settleApp(tester);
    final saved = (await tester.runAsync(() => CustomerDao().get(asha)))!;
    expect([saved.allergies, saved.skinType, saved.referredBy], ['Ammonia', 'Oily', 1]);
  });

  testWidgets('the profile shows the details', (tester) async {
    await tester.runAsync(() async {
      await _add('Bina', referredBy: await _add('Asha', allergies: 'Ammonia'));
    });
    await openScreen(tester, const CustomerProfileScreen(customerId: 1));
    expect(find.text('Allergies: Ammonia'), findsOneWidget);
    expect(find.text('1 customer'), findsOneWidget);
    await openScreen(tester, const SizedBox());
    await openScreen(tester, const CustomerProfileScreen(customerId: 2));
    expect(find.text('Referred by'), findsOneWidget);
    expect(find.textContaining('Allergies'), findsNothing);
  });

  testWidgets('allergies are shown when billing', (tester) async {
    await tester.runAsync(() async {
      await addParlourData();
      await _add('Chitra', allergies: 'Ammonia');
    });
    await openScreen(tester, const NewVisitScreen());
    await tester.tap(find.text('Chitra'));
    await tester.pumpAndSettle();
    expect(find.text('Allergies: Ammonia'), findsOneWidget);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asha'));
    await settleApp(tester);
    expect(find.textContaining('Allergies'), findsNothing);
  });
}
