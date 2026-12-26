import 'dart:convert';
import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/services/record_import.dart';
import 'package:beauty_parlour/features/import/import_screen.dart';
import 'package:excel/excel.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter/widgets.dart' show ListView, Offset, Text;
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

Future<ImportPreview> _csv(ImportKind kind, String text) => previewImport(kind, utf8.encode(text));

Matcher _refuses(String text) =>
    throwsA(isA<ImportException>().having((e) => e.message, 'message', contains(text)));

void main() {
  final tempDir = useTestDatabase();

  test('CSV files are split correctly', () {
    expect(readCsv(utf8.encode('\uFEFFa,b\r\n"x, ""y""\nz",2\n')), [
      ['a', 'b'],
      ['x, "y"\nz', '2'],
    ]);
    expect(readCsv(utf8.encode('a;b\n1,5;2')), [
      ['a', 'b'],
      ['1,5', '2'],
    ]);
    expect(readCsv(latin1.encode('né')), [
      ['né']
    ]);
  });

  test('customers are checked, and duplicates left out', () async {
    await CustomerDao().insert(
        const Customer(name: 'Asha', phone: '+91 98765 43210', createdDate: billDate));
    await CustomerDao().insert(const Customer(name: 'Bina', createdDate: billDate));
    final preview = await _csv(ImportKind.customers, '''
My customers,,
Customer Name,Mobile,DOB,Skin Type
Asha K,9876543210,,
bina,,,
Bina,9000000001,25/12/1990,oily
Chitra,9000000002,5-Mar-1985,
Chitra,,,
Other,9000000002,,

Dev,123,31/02/1990,
,9000000003,1/1/90,Shiny
''');
    expect([for (final c in preview.customers) (c.name, c.phone, c.birthDate, c.skinType)], [
      ('Bina', '9000000001', '1990-12-25', 'Oily'),
      ('Chitra', '9000000002', '1985-03-05', null),
    ]);
    expect([for (final d in preview.duplicates) d.row], [3, 4, 7, 8]);
    expect(preview.duplicates.first.reason, contains('belongs to Asha'));
    expect(preview.duplicates.last.reason, contains('row 6'));
    expect([for (final e in preview.errors) e.row], [10, 11]);
    expect(preview.errors[0].reason, allOf(contains('"123"'), contains('"31/02/1990"')));
    expect(preview.errors[1].reason,
        allOf(contains('Name is missing'), contains('"1/1/90"'), contains('skin type')));

    // Nothing is saved while there is something to correct.
    expect(preview.canSave, isFalse);
    await expectLater(preview.save(), throwsStateError);
    expect(await CustomerDao().getAll(), hasLength(2));
  });

  test('a filled-in template is read, with numbers and dates as Excel keeps them', () async {
    final excel = Excel.decodeBytes(buildImportTemplate(ImportKind.customers));
    excel['Customers']
      ..updateCell(CellIndex.indexByString('A2'), TextCellValue('Asha'))
      ..updateCell(CellIndex.indexByString('B2'), const DoubleCellValue(9876543210))
      ..updateCell(CellIndex.indexByString('C2'), const DateCellValue(year: 1990, month: 2, day: 1))
      ..updateCell(CellIndex.indexByString('A3'), const FormulaCellValue('UPPER("x")'));
    var preview = await previewImport(ImportKind.customers, excel.encode()!);
    expect(preview.customers.single.phone, '9876543210');
    expect(preview.customers.single.birthDate, '1990-02-01');
    expect(preview.errors.single.reason, contains('formula'));

    excel['Customers'].updateCell(CellIndex.indexByString('A3'), TextCellValue('Bina'));
    final bytes = excel.encode()!;
    await (await previewImport(ImportKind.customers, bytes)).save();
    expect([for (final c in await CustomerDao().getAll()) c.name], ['Asha', 'Bina']);
    // Choosing the same file again adds nothing.
    preview = await previewImport(ImportKind.customers, bytes);
    expect((preview.newCount, preview.duplicates.length, preview.canSave), (0, 2, false));
  });

  test('files that cannot be used are refused', () async {
    const kind = ImportKind.services;
    await expectLater(_csv(kind, 'Name,Phone\nAsha,1'), _refuses('Category, Service or Price'));
    await expectLater(_csv(kind, 'Category,Service,Price\n,,'), _refuses('no rows'));
    await expectLater(_csv(kind, ''), _refuses('Category'));
    await expectLater(previewImport(kind, [0x50, 0x4B, 1, 2]), _refuses('could not be read'));
    await expectLater(previewImport(kind, [0xD0, 0xCF, 0, 0]), _refuses('could not be read'));
    await expectLater(previewImport(kind, List.filled(6 << 20, 65)), _refuses('too large'));
    await expectLater(
        _csv(kind, 'Category,Service,Price\n${'a,b,1\n' * 5001}'), _refuses('more than 5000'));
  });

  test('services are added to existing and new categories', () async {
    await addParlourData();
    final hair = (await CategoryDao().getAll()).firstWhere((c) => c.name == 'Hair');
    await ServiceTypeDao().insert(
        ServiceType(categoryId: hair.id!, name: 'Old', isActive: false, createdDate: billDate));
    final bad = await _csv(ImportKind.services, '''
Category,Service Type,Service,Price,Time Taken
Hair,Old,Perm,5,
Hair,,Perm,cheap,1.5
''');
    expect(bad.errors[0].reason, contains('inactive'));
    expect(bad.errors[1].reason, allOf(contains('"cheap"'), contains('Time Taken')));

    final preview = await _csv(ImportKind.services, '''
Category,Service Type,Service,Rate,Time Taken (Minutes),Return After (Days)
hair,,cut,999,,
hair,,Spa,"₹1,200",45,30
Wax,Rica Wax,Full Arms,Rs. 350/-,,
WAX,rica wax,Half Arms,200.50,,
Wax,Rica Wax,full arms,1,,
''');
    expect([for (final d in preview.duplicates) d.row], [2, 6]);
    await preview.save();

    final services = await ServiceDao().getServices();
    Service get(String name) => services.firstWhere((s) => s.name == name);
    expect(get('Cut').defaultPrice, 200, reason: 'an existing price stays');
    final spa = get('Spa');
    expect((spa.categoryName, spa.defaultPrice, spa.durationMinutes, spa.returnAfterDays),
        ('Hair', 1200, 45, 30));
    expect((get('Half Arms').categoryName, get('Half Arms').serviceTypeName, get('Half Arms').defaultPrice),
        ('Wax', 'Rica Wax', 200.5));
    expect(get('Full Arms').serviceTypeId, get('Half Arms').serviceTypeId);
    expect((await CategoryDao().getAll()).map((c) => c.name), ['Hair', 'Skin', 'Wax']);
  });

  test('everything is saved or nothing', () async {
    final preview = await _csv(
        ImportKind.services, 'Category,Service Type,Service,Price\nWax,Rica,Arms,1\nWax,Rica,Legs,2');
    // The second service can't be saved.
    final db = await AppDatabase.instance.database;
    await db.execute("CREATE TRIGGER t BEFORE INSERT ON services WHEN NEW.name = 'Legs' "
        "BEGIN SELECT RAISE(ABORT, 'full'); END");
    await expectLater(preview.save(), throwsA(anything));
    expect(await CategoryDao().getAll(), isEmpty);
    expect(await ServiceTypeDao().getAll(), isEmpty);
    expect(await ServiceDao().getServices(), isEmpty);
  });

  testWidgets('the import opens from anywhere on its row in Settings', (tester) async {
    final settings = SettingsProvider();
    await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow'));
    await tester.runAsync(settings.loadSettings);
    await openWholeApp(tester, settings);
    await tester.tap(find.text('More'));
    await settleApp(tester);
    await tester.tap(find.text('Settings'));
    await settleApp(tester);
    final row = find.text('Import From a File');
    await tester.dragUntilVisible(
        row, find.byType(ListView).last, const Offset(0, -300));
    await settleApp(tester);
    await tester.tapAt(tester.getTopRight(row) + const Offset(60, 5));
    await settleApp(tester);
    expect(find.byType(ImportScreen), findsOneWidget);
  });

  testWidgets('a file is previewed, then added', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final shared = <Object?>[];
    messenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'),
        (call) async {
      shared.add(call.arguments);
      return 'com.whatsapp';
    });
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => tempDir().path);
    var file = 'Name,Phone\nAsha,12\nBina,9000000001';
    await openScreen(tester, ImportScreen(pickFile: () async => utf8.encode(file)));

    await tester.tap(find.text('Get the Template'));
    for (var i = 0; i < 40 && shared.isEmpty; i++) {
      await settleApp(tester);
    }
    final path = ((shared.single! as Map)['paths'] as List).single as String;
    expect(path, endsWith('Customers-Template.xlsx'));
    expect(Excel.decodeBytes(File(path).readAsBytesSync()).tables.keys, contains('Customers'));

    Future<void> choose(String button) async {
      await tester.tap(find.text(button));
      for (var i = 0; i < 40 && find.textContaining('New: ').evaluate().isEmpty; i++) {
        await settleApp(tester);
      }
    }

    await choose('Choose a File');
    expect(find.text('To Correct: 1'), findsOneWidget);
    expect(find.text('Row 2: Asha'), findsOneWidget);
    expect(find.textContaining('Add 1'), findsNothing);

    file = 'Name,Phone\nAsha,9000000002\nBina,9000000001';
    await tester.tap(find.text('Choose Another File'));
    for (var i = 0; i < 40 && find.text('Add 2 customers').evaluate().isEmpty; i++) {
      await settleApp(tester);
    }
    expect((tester.widgetList(find.byType(Text)).cast<Text>()).any((t) => t.data == 'New: 2'), isTrue);
    await tester.tap(find.text('Add 2 customers'));
    for (var i = 0; i < 40 && find.text('Add 2 customers').evaluate().isNotEmpty; i++) {
      await settleApp(tester);
    }
    expect(await tester.runAsync(() => CustomerDao().getAll()), hasLength(2));
    expect(tester.takeException(), isNull);
  });
}
