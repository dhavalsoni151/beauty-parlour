import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/brand.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/features/visits/visit_detail_screen.dart';
import 'package:beauty_parlour/shared/utils/bill_receipt.dart';
import 'package:beauty_parlour/shared/utils/brand_pdf.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

const _share = MethodChannel('dev.fluttercommunity.plus/share');
const _paths = MethodChannel('plugins.flutter.io/path_provider');

Future<Visit> _visit(int id) async => (await VisitDao().get(id))!;

void main() {
  final tempDir = useTestDatabase();

  test('the amounts add up, with a discount, a part payment and a write-off', () async {
    final id = await addBill(paid: 400);
    expect(receiptAmounts(await _visit(id)),
        [('Total', '₹1,000'), ('Paid', '₹400'), ('Balance due', '₹600')]);
    await WriteOffDao().writeOff(id, 'Moved away');
    expect(receiptAmounts(await _visit(id)), [
      ('Total', '₹1,000'),
      ('Paid', '₹400'),
      ('Written off', '₹600'),
      ('Balance due', '₹0'),
    ]);
    final db = await AppDatabase.instance.database;
    await db.update('visits', {'subtotal': 1200, 'discount_amount': 200});
    expect(receiptAmounts(await _visit(id)).take(2),
        [('Subtotal', '₹1,200'), ('Discount', '- ₹200')]);
  });

  test('the message gives the date, and what is owed only when something is', () async {
    final owed = billMessage(await _visit(await addBill(paid: 400)), 'Glow');
    expect(owed, startsWith('Hi Asha, thank you for visiting Glow!\nYour visit on 15-Jan-2026:'));
    expect(owed, contains('• Cut — ₹1,000'));
    expect(owed, contains('Paid: ₹400\nStill to pay: ₹600'));
    expect(billMessage(await _visit(await addBill(paid: 1000)), 'Glow'),
        isNot(anyOf(contains('Paid'), contains('Still to pay'))));
  });

  test('a long bill makes a PDF, with letters the font does not have', () async {
    final visit = await _visit(await addBill(paid: 400));
    visit.services = [for (var i = 0; i < 60; i++) billLine(100)];
    Future<ByteData> font(String name) async =>
        ByteData.sublistView(await File('assets/fonts/$name.ttf').readAsBytes());
    final brand = BrandPdf(
      Brand.fromSettings({'parlour_name': 'Glow आशा', 'phone': '98765', 'address': 'Pune'}),
      regular: await font('Roboto-Regular'),
      bold: await font('Roboto-Bold'),
      logo: await File('assets/images/logo.png').readAsBytes(),
    );
    final pdf = await buildReceiptPdf(brand, visit);
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
  });

  group('from the bill', () {
    late List<Map<Object?, Object?>> shared;
    setUp(() {
      shared = [];
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_share, (call) async {
        shared.add(call.arguments as Map<Object?, Object?>);
        return 'com.whatsapp';
      });
      messenger.setMockMethodCallHandler(_paths, (_) async => tempDir().path);
      addTearDown(() {
        messenger.setMockMethodCallHandler(_share, null);
        messenger.setMockMethodCallHandler(_paths, null);
      });
    });

    testWidgets('as a PDF or a message', (tester) async {
      final id = (await tester.runAsync(() => addBill(paid: 400)))!;
      await openScreen(tester, VisitDetailScreen(visitId: id));
      await tester.tap(find.byTooltip('Share bill'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send as a PDF'));
      for (var i = 0; i < 20 && shared.isEmpty; i++) {
        await settleApp(tester);
      }
      final path = (shared.single['paths'] as List).single as String;
      expect(path, endsWith('Bill-$id.pdf'));
      expect(File(path).readAsBytesSync().length, greaterThan(1000));

      await tester.tap(find.byTooltip('Share bill'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send as a Message'));
      await settleApp(tester);
      await tester.tap(find.text('Share on WhatsApp'));
      await settleApp(tester);
      expect(shared.last['text'], contains('Still to pay: ₹600'));
    });

    testWidgets('but not once it is cancelled', (tester) async {
      final id = (await tester.runAsync(() async {
        final id = await addBill();
        await VisitDao().cancelVisit(id, 'Mistake');
        return id;
      }))!;
      await openScreen(tester, VisitDetailScreen(visitId: id));
      expect(find.byTooltip('Share bill'), findsNothing);
    });
  });
}
