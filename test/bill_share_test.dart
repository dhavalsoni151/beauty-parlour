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
    expect(owed, '''
✨ *Glow* ✨

Hi Asha! Thank you for visiting us. It was lovely to have you! 💖

🧾 *Your visit on 15-Jan-2026*
💅 Cut — ₹1,000

💰 *Total: ₹1,000*
✅ Paid: ₹400
⏳ Still to pay: ₹600

Stay beautiful, and see you again soon! 🌸''');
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

    Future<void> share(WidgetTester tester, [String button = 'Share bill']) async {
      final count = shared.length;
      await tester.tap(find.byTooltip(button));
      await waitForShares(tester, count + 1);
    }

    testWidgets('the PDF at once, then the message', (tester) async {
      final id = (await tester.runAsync(() => addBill(paid: 400)))!;
      await openScreen(tester, VisitDetailScreen(visitId: id));
      await tester.tap(find.byTooltip('Share bill'));
      await tester.tap(find.byTooltip('Share bill')); // a quick second tap
      await waitForShares(tester, 1);
      expect(shared, hasLength(1));
      final path = (shared.single['paths'] as List).single as String;
      expect(path, endsWith('Bill-$id.pdf'));
      expect(File(path).readAsBytesSync().length, greaterThan(1000));

      await tester.tap(find.text('Send Message'));
      await waitForShares(tester, 2);
      expect(shared.last['paths'], isNull);
      expect(shared.last['text'], contains('Still to pay: ₹600'));

      // The PDF alone is fine too.
      await share(tester);
      await tester.tap(find.text('Not Now'));
      await settleApp(tester);
      expect(shared, hasLength(3));
      expect(find.text('Send Message'), findsNothing);
    });

    testWidgets('an app that takes both gets no second message', (tester) async {
      result = 'com.google.android.gm/.Compose';
      final id = (await tester.runAsync(addBill))!;
      await openScreen(tester, VisitDetailScreen(visitId: id));
      await share(tester);
      expect(shared.single['text'], contains('Thank you for visiting us'));
      expect(find.text('Send Message'), findsNothing);
    });

    Future<void> openWithLinks(WidgetTester tester) async {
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
    }

    List<bool?> ticks(WidgetTester tester) => [
          for (final t in _links)
            tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, t)).value,
        ];
    String message(WidgetTester tester) =>
        tester.widget<TextField>(find.widgetWithText(TextField, 'Message')).controller!.text;
    Future<Map<int, DateTime>?> asked(WidgetTester tester) =>
        tester.runAsync(() => ReminderDao().lastSent(ReminderType.review));

    testWidgets('ticks change the message, are remembered, and ask for one review',
        (tester) async {
      await openWithLinks(tester);
      await share(tester);
      // At first the message footer decides.
      expect(ticks(tester), [true, false, false]);
      expect(message(tester), contains('📸 Follow us on Instagram: https://www.instagram.com/glow.studio'));
      await tester.enterText(find.widgetWithText(TextField, 'Message'), 'Dear ${message(tester)}');
      for (final t in _links) {
        await tester.ensureVisible(find.text(t));
        await tester.tap(find.text(t));
        await settleApp(tester);
      }
      expect(message(tester), startsWith('Dear ✨'), reason: 'what was typed stays');
      expect(message(tester), isNot(contains('instagram.com')));
      expect(message(tester), endsWith('Find us on Google: https://maps.example/glow\n\n'
          '⭐ Loved your visit? Please leave us a review: https://review.example/glow'));
      // Remembered even when the message isn't sent, which asks for no review.
      await tester.ensureVisible(find.text('Not Now'));
      await tester.tap(find.text('Not Now'));
      await settleApp(tester);
      expect(await asked(tester), isEmpty);

      // The next PDF has the remembered links, so it asks for the review.
      await share(tester);
      expect(ticks(tester), [false, true, true]);
      expect(await asked(tester), hasLength(1));
      await tester.ensureVisible(find.text('Send Message'));
      await tester.tap(find.text('Send Message'));
      await waitForShares(tester, 3);
      expect(shared.last['text'], contains('review.example'));
      expect(await tester.runAsync(() => ReminderDao().getForCustomer(1)), hasLength(1));

      await share(tester);
      expect(ticks(tester), [false, true, false]);
      expect(find.text('This customer was already asked.'), findsOneWidget);
      expect(message(tester), isNot(contains('review.example')));
      await tester.tap(find.text('Google Profile'));
      await settleApp(tester);
      // The next customer is still asked.
      expect(await tester.runAsync(() => SettingsDao().getSetting('bill_links')), 'review');
    });

    testWidgets('backing out of the PDF shares nothing and asks for nothing', (tester) async {
      result = '';
      await tester.runAsync(() => SettingsDao().setSetting('bill_links', 'review'));
      await openWithLinks(tester);
      await share(tester);
      expect(find.text('Send Message'), findsNothing);
      expect(await asked(tester), isEmpty);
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
