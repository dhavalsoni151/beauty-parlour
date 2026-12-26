import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/message_template.dart';
import 'package:beauty_parlour/core/models/reminder_models.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/payments/pending_payments_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

const _share = MethodChannel('dev.fluttercommunity.plus/share');

/// Asha owes ₹600 and ₹250 on two bills and has paid a third. Bina owes ₹90.
Future<int> _addDues() async {
  final asha = await CustomerDao().insert(const Customer(name: 'Asha', createdDate: billDate));
  final bina = await CustomerDao().insert(const Customer(name: 'Bina', createdDate: billDate));
  await addBill(customerId: asha, total: 250, date: '2026-02-03T10:00:00.000');
  await addBill(customerId: asha, paid: 400);
  await addBill(customerId: asha, paid: 1000, date: '2026-03-01T10:00:00.000');
  await addBill(customerId: bina, total: 90, date: '2026-01-10T10:00:00.000');
  return asha;
}

void main() {
  useTestDatabase();

  test('text inside a value is not filled in again', () {
    expect(MessageTemplate.fill('{a} {b} {c}', {'a': '{b}', 'b': 'x'}), '{b} x {c}');
  });

  group('Pending Payments', () {
    late int asha;
    late List<String> shared;
    late String shareResult;

    setUp(() {
      shared = [];
      shareResult = 'com.whatsapp';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_share, (call) async {
        shared.add((call.arguments as Map)['text'] as String);
        return shareResult;
      });
    });

    Future<void> open(WidgetTester tester) async {
      asha = (await tester.runAsync(_addDues))!;
      await openScreen(tester, const PendingPaymentsScreen());
    }

    // The newest bill is first, which is one of Asha's.
    Future<void> remind(WidgetTester tester) async {
      await tester.tap(find.text('Remind').first);
      await settleApp(tester);
    }

    Future<List<Reminder>> reminders(WidgetTester tester) async =>
        (await tester.runAsync(() => ReminderDao().getForCustomer(asha)))!;

    testWidgets('one message covers every unpaid bill and is recorded', (tester) async {
      await open(tester);
      expect(find.text('Not reminded yet'), findsNWidgets(3));
      await remind(tester);
      expect(shared, isEmpty);
      await tester.tap(find.text('Share on WhatsApp'));
      await settleApp(tester);

      expect(shared.single, contains('Hi Asha'));
      expect(shared.single, contains('₹850 is due for your visit on 15-Jan-2026 and 03-Feb-2026.'));
      expect(shared.single, endsWith('My Beauty Parlour'));
      final reminder = (await reminders(tester)).single;
      expect([reminder.type, reminder.status, reminder.reason],
          [ReminderType.payment, ReminderStatus.opened, 'Payment due: ₹850']);
      expect(find.text('Last reminded ${AppFormatters.formatDate(DateTime.now())}'),
          findsNWidgets(2));
      expect(find.text('Not reminded yet'), findsOneWidget);
    });

    testWidgets('a message that was not shared is not recorded', (tester) async {
      await open(tester);
      await remind(tester);
      await tester.tap(find.text('Cancel'));
      await settleApp(tester);
      expect(shared, isEmpty);

      shareResult = '';
      await remind(tester);
      await tester.tap(find.text('Share on WhatsApp'));
      await settleApp(tester);
      expect(shared, hasLength(1));
      expect(await reminders(tester), isEmpty);
    });

    testWidgets('the wording can be changed and put back', (tester) async {
      Future<void> edit(Future<void> Function() change) async {
        await tester.tap(find.byTooltip('Edit reminder message'));
        await settleApp(tester);
        await change();
        await tester.tap(find.text('Save'));
        await settleApp(tester);
      }

      await open(tester);
      await edit(() => tester.enterText(find.byType(TextField), '{customer_name}: {amount_due}'));
      await remind(tester);
      expect(find.text('Asha: ₹850'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await settleApp(tester);

      await edit(() => tester.tap(find.text('Use Standard Message')));
      await remind(tester);
      expect(find.textContaining('gentle reminder'), findsOneWidget);
    });
  });

  test('only shared payment messages count as payment reminders', () async {
    final asha = await _addDues();
    Future<void> add(ReminderType type, ReminderStatus status, String date) => ReminderDao()
        .insertReminder(
            Reminder(customerId: asha, reminderDate: date, type: type, status: status));
    await add(ReminderType.payment, ReminderStatus.opened, '2026-04-01T09:00:00.000');
    await add(ReminderType.payment, ReminderStatus.opened, '2026-03-01T09:00:00.000');
    await add(ReminderType.payment, ReminderStatus.previewed, '2026-05-01T09:00:00.000');
    await add(ReminderType.comeBack, ReminderStatus.opened, '2026-06-01T09:00:00.000');
    expect(await ReminderDao().lastSent(ReminderType.payment), {asha: DateTime(2026, 4, 1, 9)});
  });

  group('reminders from before version 12 were about coming back', () {
    late int asha;
    setUp(() async {
      asha = await _addDues();
      await ReminderDao().insertReminder(Reminder(customerId: asha, reminderDate: billDate));
    });

    Future<void> expectComeBack() async {
      final db = await AppDatabase.instance.database;
      expect((await db.query('reminders')).single['reminder_type'], 'COME_BACK');
    }

    test('after an upgrade', () async {
      final db = await AppDatabase.instance.database;
      await db.execute('ALTER TABLE reminders DROP COLUMN reminder_type');
      await db.execute('PRAGMA user_version = 11');
      await AppDatabase.instance.close();
      await expectComeBack();
    });

    test('after restoring an older backup', () async {
      final file = jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;
      file['schemaVersion'] = file['version'] = 11;
      for (final r in file['reminders'] as List) {
        (r as Map).remove('reminder_type');
      }
      await BackupService().importData(file);
      await expectComeBack();
    });
  });
}
