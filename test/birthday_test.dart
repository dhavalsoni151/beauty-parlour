import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/birthday.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/message_template.dart';
import 'package:beauty_parlour/core/models/reminder_models.dart';
import 'package:beauty_parlour/features/reminders/birthdays_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

Customer _customer(String? birthDate, {String name = 'Asha', int? id = 1}) =>
    Customer(id: id, name: name, birthDate: birthDate, createdDate: billDate);

/// When the birthday is shown on [today], or null if it isn't.
String? _shown(String? birthDate, DateTime today, {DateTime? greeted}) =>
    Birthday.upcoming([_customer(birthDate)], {if (greeted != null) 1: greeted}, now: today)
        .firstOrNull
        ?.when;

void main() {
  useTestDatabase();

  group('which birthdays are shown', () {
    test('today and the next 7 days', () {
      final late = DateTime(2026, 6, 10, 23, 59);
      expect(_shown('1990-06-10', late), 'Today');
      expect(_shown('1990-06-11', late), 'Tomorrow');
      expect(_shown('1990-06-17', late), 'In 7 days, 17 Jun');
      expect(_shown('1990-06-18', late), isNull);
      expect(_shown('1990-06-09', late), isNull);
      expect(_shown(null, late), isNull);
      expect(_shown('unknown', late), isNull);
    });

    test('across New Year', () {
      expect(_shown('1990-01-02', DateTime(2026, 12, 30)), 'In 3 days, 02 Jan');
      expect(_shown('1990-12-31', DateTime(2027, 1, 1)), isNull);
    });

    test('29 February is kept on 28 February when there is no 29th', () {
      expect(_shown('1992-02-29', DateTime(2027, 2, 28)), 'Today');
      expect(_shown('1992-02-29', DateTime(2027, 3, 1)), isNull);
      expect(_shown('1992-02-29', DateTime(2028, 2, 28)), 'Tomorrow');
      expect(_shown('1992-02-29', DateTime(2028, 2, 29)), 'Today');
    });

    test('not again after greeting, until the next birthday', () {
      final greeted = DateTime(2026, 12, 30, 10);
      expect(_shown('1990-01-02', DateTime(2026, 12, 31), greeted: greeted), isNull);
      expect(_shown('1990-01-02', DateTime(2027, 1, 2), greeted: greeted), isNull);
      expect(_shown('1990-01-02', DateTime(2027, 12, 30), greeted: greeted), isNotNull);
      // Greeted for January's birthday; another falls in the same year.
      expect(_shown('1990-01-02', DateTime(2027, 12, 30), greeted: DateTime(2027, 1, 2)), isNotNull);
      expect(_shown('1990-06-10', DateTime(2026, 6, 10), greeted: DateTime(2026, 6, 3)), isNull);
    });

    test('soonest first', () {
      final list = Birthday.upcoming([
        _customer('1990-06-12', name: 'Later'),
        _customer('1990-06-10', name: 'Now', id: 2),
      ], {}, now: DateTime(2026, 6, 10));
      expect(list.map((b) => b.customer.name), ['Now', 'Later']);
    });
  });

  group('the message', () {
    String message(String offer, int? days) =>
        Birthday.upcoming([_customer('1990-12-28')], {}, now: DateTime(2026, 12, 26)).single.message(
            MessageTemplate.birthday.standardText,
            parlourName: 'Rose',
            offer: offer,
            offerDays: days);

    test('has the offer and its last day, counted from the birthday', () {
      expect(message('20% off', 7), contains('gift: 20% off\nValid until 04-Jan-2027\n\nWith love,\nRose'));
    });

    test('leaves out what is not set', () {
      expect(message('20% off', null), contains('gift: 20% off\n\nWith love'));
      expect(message('', 7), contains('year ahead.\n\nWith love'));
    });
  });

  testWidgets('greeting a customer from the birthdays card', (tester) async {
    final shared = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'), (call) async {
      shared.add((call.arguments as Map)['text'] as String);
      return 'com.whatsapp';
    });
    final today = DateTime.now().toIso8601String().substring(5, 10);
    await tester.runAsync(() async {
      // 1992 was a leap year, so this works on 29 February too.
      await CustomerDao().insert(_customer('1992-$today', id: null));
      await CustomerDao().insert(
          _customer('1992-$today', name: 'Inactive', id: null).copyWith(isActive: false));
    });
    await openScreen(tester, const Scaffold(body: BirthdaysCard()));
    expect(find.text('Today'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit birthday message'));
    await settleApp(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Offer (Optional)'), 'Free manicure');
    await tester.tap(find.text('Save'));
    await settleApp(tester);

    await tester.tap(find.text('Greet'));
    await settleApp(tester);
    await tester.tap(find.text('Share on WhatsApp'));
    await settleApp(tester);

    expect(shared.single, contains('Happy Birthday, Asha!'));
    expect(shared.single, contains('Free manicure'));
    expect(find.text('No one to greet in the next 7 days.'), findsOneWidget);
    final sent = (await tester.runAsync(() => ReminderDao().getForCustomer(1)))!;
    expect(sent.single.type, ReminderType.birthday);
  });
}
