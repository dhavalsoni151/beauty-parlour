import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/brand.dart';
import 'package:beauty_parlour/core/models/reminder_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/visits/visit_detail_screen.dart';
import 'package:beauty_parlour/shared/utils/bill_receipt.dart';
import 'package:beauty_parlour/shared/utils/brand_pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

const _share = MethodChannel('dev.fluttercommunity.plus/share');
const _paths = MethodChannel('plugins.flutter.io/path_provider');

const _links = ['Instagram', 'Google Profile', 'Ask for a Review'];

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
    final pdf = await buildReceiptPdf(brand, visit,
        links: [(label: 'Find us on Google', url: 'https://maps.example/glow')]);
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(String.fromCharCodes(pdf), contains('https://maps.example/glow'));
  });

  group('from the bill', () {
    late List<Map<Object?, Object?>> shared;
    late String result;
    setUp(() {
      shared = [];
      result = 'com.whatsapp';
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_share, (call) async {
        shared.add(call.arguments as Map<Object?, Object?>);
        return result;
      });
      messenger.setMockMethodCallHandler(_paths, (_) async => tempDir().path);
      addTearDown(() {
        messenger.setMockMethodCallHandler(_share, null);
        messenger.setMockMethodCallHandler(_paths, null);
      });
    });

    Future<void> waitForShares(WidgetTester tester, int count) async {
      for (var i = 0; i < 20 && shared.length < count; i++) {
        await settleApp(tester);
      }
      await settleApp(tester);
    }

    testWidgets('always as a PDF, with the message only while it is ticked', (tester) async {
      final id = (await tester.runAsync(() => addBill(paid: 400)))!;
      await openScreen(tester, VisitDetailScreen(visitId: id));
      void expectPdf() {
        final path = (shared.last['paths'] as List).single as String;
        expect(path, endsWith('Bill-$id.pdf'));
        expect(File(path).readAsBytesSync().length, greaterThan(1000));
      }

      await tester.tap(find.byTooltip('Share bill'));
      await settleApp(tester);
      await tester.tap(find.text('Continue'));
      await settleApp(tester);
      expect(shared, isEmpty, reason: 'the message is checked first');
      await tester.tap(find.text('Share on WhatsApp'));
      await waitForShares(tester, 1);
      expectPdf();
      expect(shared.last['text'], contains('Still to pay: ₹600'));
      expect(shared, hasLength(1), reason: 'the message follows later');
      await leaveAndComeBack(tester);
      expect(shared, hasLength(2));
      expect(shared.last['paths'], isNull);
      expect(shared.last['text'], contains('Still to pay: ₹600'));

      await tester.tap(find.byTooltip('Share bill'));
      await settleApp(tester);
      await tester.tap(find.text('Message'));
      await settleApp(tester);
      await tester.tap(find.text('Share on WhatsApp'));
      await waitForShares(tester, 3);
      expectPdf();
      expect(shared.last['text'], isNull);
      await leaveAndComeBack(tester);
      expect(shared, hasLength(3));

      // It stays off for the next bill.
      await tester.tap(find.byTooltip('Share bill'));
      await settleApp(tester);
      expect(find.text('Continue'), findsNothing);
    });

    testWidgets('an app that takes both gets no second message', (tester) async {
      result = 'com.google.android.gm/.Compose';
      final id = (await tester.runAsync(addBill))!;
      await openScreen(tester, VisitDetailScreen(visitId: id));
      await tester.tap(find.byTooltip('Share bill'));
      await settleApp(tester);
      await tester.tap(find.text('Continue'));
      await settleApp(tester);
      await tester.tap(find.text('Share on WhatsApp'));
      await waitForShares(tester, 1);
      await leaveAndComeBack(tester);
      expect(shared.single['text'], contains('thank you for visiting'));
    });

    testWidgets('with the ticked links, and a review request only once', (tester) async {
      final id = (await tester.runAsync(() async {
        final settings = SettingsDao();
        await settings.setSetting('instagram', '@glow.studio');
        await settings.setSetting('map_link', 'https://maps.example/glow');
        await settings.setSetting('review_link', 'https://review.example/glow');
        await settings.setSetting('message_footer', 'instagram');
        return addBill(paid: 1000);
      }))!;
      await openScreen(tester, VisitDetailScreen(visitId: id));
      await tester.runAsync(
          () => tester.element(find.byType(VisitDetailScreen)).read<SettingsProvider>().loadSettings());
      bool? isTicked(String title) =>
          tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, title)).value;
      Future<void> open() async {
        await tester.tap(find.byTooltip('Share bill'));
        await settleApp(tester);
      }

      Future<String> send() async {
        final count = shared.length;
        await tester.tap(find.text('Continue'));
        await settleApp(tester);
        await tester.tap(find.text('Share on WhatsApp'));
        await waitForShares(tester, count + 1);
        final text = shared.last['text'] as String;
        await leaveAndComeBack(tester); // the message follows
        return text;
      }

      // At first the message footer decides.
      await open();
      expect([for (final t in _links) isTicked(t)], [true, false, false]);
      await tester.tap(find.text('Instagram'));
      await tester.tap(find.text('Google Profile'));
      await tester.tap(find.text('Ask for a Review'));
      await settleApp(tester);
      // Remembered even when nothing is sent.
      await tester.tapAt(const Offset(5, 5));
      await settleApp(tester);
      await open();
      expect([for (final t in _links) isTicked(t)], [false, true, true]);
      final text = await send();
      expect(text, isNot(contains('glow.studio')));
      expect(text, contains('Find us on Google: https://maps.example/glow'));
      expect(text, contains('Please leave us a review: https://review.example/glow'));

      await open();
      expect([for (final t in _links) isTicked(t)], [false, true, false]);
      expect(find.text('This customer was already asked.'), findsOneWidget);
      await tester.tap(find.text('Instagram'));
      await tester.pump();
      final second = await send();
      expect(second, contains('https://www.instagram.com/glow.studio'));
      expect(second, isNot(contains('review.example')));
      // It is still asked of the next customer.
      expect((await tester.runAsync(() => SettingsDao().getSetting('bill_links')))!.split(','),
          unorderedEquals(['instagram', 'googleProfile', 'review']));
    });

    testWidgets('a request that was not sent can be made again', (tester) async {
      result = '';
      final id = (await tester.runAsync(() async {
        await SettingsDao().setSetting('review_link', 'https://review.example/glow');
        return addBill();
      }))!;
      await openScreen(tester, VisitDetailScreen(visitId: id));
      await tester.runAsync(
          () => tester.element(find.byType(VisitDetailScreen)).read<SettingsProvider>().loadSettings());
      await tester.tap(find.byTooltip('Share bill'));
      await settleApp(tester);
      await tester.tap(find.text('Ask for a Review'));
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await settleApp(tester);
      await tester.tap(find.text('Share on WhatsApp'));
      await waitForShares(tester, 1);
      expect(shared, hasLength(1));
      expect(await tester.runAsync(() => ReminderDao().lastSent(ReminderType.review)), isEmpty);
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
