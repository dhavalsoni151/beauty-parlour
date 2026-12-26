import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/brand.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/features/services/categories_screen.dart';
import 'package:beauty_parlour/features/services/price_list.dart';
import 'package:beauty_parlour/shared/utils/brand_pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

/// Adds to the test parlour a Rica Wax type under Skin with two services, one
/// of them inactive.
Future<void> _addTyped() async {
  final skin = (await CategoryDao().getAll()).firstWhere((c) => c.name == 'Skin').id!;
  final wax = await ServiceTypeDao()
      .insert(ServiceType(categoryId: skin, name: 'Rica Wax', createdDate: billDate));
  for (final (name, active) in [('Full Arms', true), ('Old Service', false)]) {
    await ServiceDao().insert(Service(
        categoryId: skin,
        serviceTypeId: wax,
        name: name,
        defaultPrice: 450,
        isActive: active,
        createdDate: billDate));
  }
}

void main() {
  final tempDir = useTestDatabase();

  test('active services are listed by category and type, favourites in their place', () async {
    await addParlourData();
    await _addTyped();
    final cut = (await ServiceDao().getServices()).firstWhere((s) => s.name == 'Cut');
    await ServiceDao().update(cut.copyWith(displayOrder: -1));
    final sections = await loadPriceSections(await CategoryDao().getAll(activeOnly: true));
    expect([
      for (final s in sections)
        (s.category, {for (final g in s.groups.entries) g.key: [for (final v in g.value) v.name].join(',')}.toString())
    ], [
      ('Hair', '{: Cut,Colour}'),
      ('Skin', '{: Facial, Rica Wax: Full Arms}'),
    ]);
  });

  test('a long list runs over several pages', () async {
    Future<ByteData> font(String name) async =>
        ByteData.sublistView(await File('assets/fonts/$name.ttf').readAsBytes());
    final pdf = await buildPriceListPdf(
      BrandPdf(
        Brand.fromSettings({'parlour_name': 'Glow', 'phone': '98765', 'address': 'Pune'}),
        regular: await font('Roboto-Regular'),
        bold: await font('Roboto-Bold'),
      ),
      [
        for (final c in ['Hair', 'Skin'])
          (category: c, groups: {'': [for (var i = 0; i < 60; i++) billService(100.0 + i)]}),
      ],
      DateTime(2026, 1, 15),
    );
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(RegExp(r'/Type\s*/Page\b').allMatches(String.fromCharCodes(pdf)).length, greaterThan(1));
  });

  testWidgets('the chosen categories are shared as a PDF', (tester) async {
    final shared = <Map<Object?, Object?>>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'),
        (call) async {
      shared.add(call.arguments as Map<Object?, Object?>);
      return 'com.whatsapp';
    });
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => tempDir().path);
    await tester.runAsync(addParlourData);
    await openScreen(tester, const CategoriesScreen());
    await tester.tap(find.byTooltip('Share price list'));
    await settleApp(tester);
    ElevatedButton share() =>
        tester.widget(find.widgetWithText(ElevatedButton, 'Share PDF'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Hair'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Skin'));
    await tester.pump();
    expect(share().onPressed, isNull);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Skin'));
    await tester.pump();
    await tester.tap(find.text('Share PDF'));
    for (var i = 0; i < 20 && shared.isEmpty; i++) {
      await settleApp(tester);
    }
    final path = (shared.single['paths'] as List).single as String;
    expect(path, contains('Price-List-'));
    expect(File(path).readAsBytesSync().length, greaterThan(1000));
  });
}
