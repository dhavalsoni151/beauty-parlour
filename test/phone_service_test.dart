import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/services/phone_service.dart';
import 'package:beauty_parlour/features/customers/customer_form_screen.dart';
import 'package:beauty_parlour/features/customers/customer_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

const _channel = MethodChannel('beauty_parlour/phone');

void main() {
  useTestDatabase();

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
      expect(calls, [('dial', '98765 43210'), ('openWhatsApp', '919876543210')]);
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
  });
}
