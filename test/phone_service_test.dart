import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/services/phone_service.dart';
import 'package:beauty_parlour/features/customers/customer_form_screen.dart';
import 'package:beauty_parlour/features/customers/customer_profile_screen.dart';
import 'package:beauty_parlour/features/payments/pending_payments_screen.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/settings/settings_screen.dart';
import 'package:beauty_parlour/features/visits/visit_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

const _channel = MethodChannel('beauty_parlour/phone');
const _paths = MethodChannel('plugins.flutter.io/path_provider');
const _share = MethodChannel('dev.fluttercommunity.plus/share');

void main() {
  final tempDir = useTestDatabase();

  test('WhatsApp numbers get a country code, Indian unless they have one', () {
    const numbers = {
      '98765 43210': '919876543210',
      '098765-43210': '919876543210',
      '919876543210': '919876543210',
      '+91 98765 43210': '919876543210',
      '+44 20 7946 0000': '442079460000',
      '0044 20 7946 0000': '442079460000',
      '43210': null,
      '+12': null,
      '': null,
    };
    for (final MapEntry(key: phone, value: number) in numbers.entries) {
      expect(PhoneService.whatsAppNumber(phone), number, reason: phone);
    }
  });

  group('sharing with a customer', () {
    late List<Map<Object?, Object?>> chats;
    late List<Map<Object?, Object?>> shared;
    late Object? Function() answer;
    setUp(() {
      chats = [];
      shared = [];
      answer = () => true;
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_channel, (call) async {
        expect(call.method, 'sendOnWhatsApp');
        chats.add(call.arguments as Map<Object?, Object?>);
        return answer();
      });
      messenger.setMockMethodCallHandler(_paths, (_) async => tempDir().path);
      messenger.setMockMethodCallHandler(_share, (call) async {
        shared.add(call.arguments as Map<Object?, Object?>);
        return 'com.whatsapp';
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(_channel, null);
        messenger.setMockMethodCallHandler(_share, null);
        messenger.setMockMethodCallHandler(_paths, null);
      });
    });

    Future<int> openBill(WidgetTester tester, String? phone) async {
      final id = (await tester.runAsync(() async => addBill(
          paid: 400,
          customerId: await CustomerDao()
              .insert(Customer(name: 'Asha', phone: phone, createdDate: billDate)))))!;
      await openScreen(tester, VisitDetailScreen(visitId: id));
      return id;
    }

    Future<void> waitFor(WidgetTester tester, List<Object?> list, int count) async {
      for (var i = 0; i < 20 && list.length < count; i++) {
        await settleApp(tester);
      }
      await settleApp(tester);
    }

    /// Shares the PDF; the message then waits.
    Future<void> shareBill(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Share bill'));
      for (var i = 0; i < 20 && find.text('Send Message').evaluate().isEmpty; i++) {
        await settleApp(tester);
      }
    }

    testWidgets('a bill opens their chat, with the PDF and then the message', (tester) async {
      final id = await openBill(tester, '98765 43210');
      await shareBill(tester);
      expect(chats.single['phone'], '919876543210');
      expect(chats.single['business'], isFalse);
      expect(chats.single['text'], isNull);
      expect(chats.single['pdfName'], 'Bill-$id.pdf');
      expect((chats.single['pdf'] as Uint8List).length, greaterThan(1000));

      // WhatsApp can't take both at once, so the message follows.
      await tester.tap(find.text('Send Message'));
      await waitFor(tester, chats, 2);
      expect(chats, hasLength(2));
      expect(chats.last['phone'], '919876543210');
      expect(chats.last['pdf'], isNull);
      expect(chats.last['text'], contains('Still to pay: ₹600'));
      expect(find.text('Send Message'), findsNothing);
      expect(shared, isEmpty);
    });

    testWidgets('WhatsApp Business is used once it is chosen',
        (tester) async {
      await openScreen(tester, const SettingsScreen());
      final row = find.text('WhatsApp to Use');
      await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text('WhatsApp Business'));
      await settleApp(tester);
      expect(find.text('WhatsApp Business'), findsOneWidget);
      expect(await tester.runAsync(() => SettingsDao().getSetting('whatsapp_app')), 'business');

      await openBill(tester, '98765 43210');
      final settings = tester.element(find.byType(VisitDetailScreen)).read<SettingsProvider>();
      await tester.runAsync(settings.loadSettings);
      await settleApp(tester);
      await shareBill(tester);
      await tester.tap(find.text('Send Message'));
      await waitFor(tester, chats, 2);
      expect(chats.map((c) => c['business']), [true, true]);
    });

    testWidgets('a reminder for a bill opens their chat', (tester) async {
      await openBill(tester, '98765 43210');
      await openScreen(tester, const PendingPaymentsScreen());
      await tester.tap(find.text('Remind'));
      await settleApp(tester);
      await tester.tap(find.text('Share on WhatsApp'));
      await settleApp(tester);
      expect(chats.single['phone'], '919876543210');
      expect(shared, isEmpty);
      expect((await tester.runAsync(() => ReminderDao().getForCustomer(1)))!, hasLength(1));
    });

    for (final (reason, phone, reply) in <(String, String?, Object? Function())>[
      ('no phone number', null, () => true),
      ('half a phone number', '43210', () => true),
      ('no WhatsApp', '9876543210', () => false),
      ('a chat that fails', '9876543210', () => throw PlatformException(code: 'x')),
    ]) {
      testWidgets('$reason means the share sheet opens', (tester) async {
        answer = reply;
        await openBill(tester, phone);
        await shareBill(tester);
        expect(shared.single['paths'], hasLength(1));
        await tester.tap(find.text('Send Message'));
        await waitFor(tester, shared, 2);
        expect(shared.last['paths'], isNull);
        expect(shared.last['text'], contains('Still to pay: ₹600'));
      });
    }
  });

  group('screens', () {
    late List<(String, Object?)> calls;
    late Object? Function(String method) answer;
    setUp(() {
      calls = [];
      answer = (_) => true;
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_channel, (call) async {
        calls.add((call.method, call.arguments));
        return answer(call.method);
      });
      addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
    });

    Future<void> openProfile(WidgetTester tester, String? phone) async {
      await tester.runAsync(() => CustomerDao()
          .insert(Customer(name: 'Asha', phone: phone, createdDate: billDate)));
      await openScreen(tester, const CustomerProfileScreen(customerId: 1));
    }

    testWidgets('call and WhatsApp open with the number', (tester) async {
      await openProfile(tester, '98765 43210');
      await tester.tap(find.text('Call'));
      await tester.tap(find.text('WhatsApp'));
      await tester.pumpAndSettle();
      expect(calls.first, ('dial', '98765 43210'));
      expect(calls.last.$1, 'openWhatsApp');
      expect(calls.last.$2, {'phone': '919876543210', 'business': false});
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a customer without a phone number gets a message', (tester) async {
      await openProfile(tester, null);
      await tester.tap(find.text('Call'));
      await tester.pumpAndSettle();
      expect(find.textContaining('has no phone number'), findsOneWidget);
      expect(calls, isEmpty);
    });

    testWidgets('a phone without WhatsApp gets a message', (tester) async {
      answer = (_) => false;
      await openProfile(tester, '9876543210');
      await tester.tap(find.text('WhatsApp'));
      await tester.pumpAndSettle();
      expect(find.text('WhatsApp is not installed on this phone.'), findsOneWidget);
    });

    testWidgets('a contact fills in a new customer', (tester) async {
      answer = (_) => {'name': 'Bina Shah', 'phone': '+91 98765 43210'};
      await openScreen(tester, const CustomerFormScreen());
      await tester.tap(find.text('Choose from Contacts'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Bina Shah'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '+91 98765 43210'), findsOneWidget);

      answer = (_) => null; // went back
      await tester.tap(find.text('Choose from Contacts'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Bina Shah'), findsOneWidget);

      answer = (_) => throw PlatformException(code: 'unreadable');
      await tester.tap(find.text('Choose from Contacts'));
      await tester.pumpAndSettle();
      expect(find.text('The contact could not be read. Please type the details.'), findsOneWidget);
    });

    testWidgets('a contact gives a saved customer only a number', (tester) async {
      answer = (_) => {'name': 'Bina Home', 'phone': '+91 98765 43210'};
      await tester.runAsync(() =>
          CustomerDao().insert(const Customer(name: 'Bina Shah', createdDate: billDate)));
      await openScreen(tester, const CustomerFormScreen(customerId: 1));
      await tester.tap(find.byTooltip('Choose from Contacts'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Bina Shah'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '+91 98765 43210'), findsOneWidget);
    });
  });
}
