import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:beauty_parlour/features/settings/backup_reminder_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/test_database.dart';

void main() {
  useTestDatabase();
  final now = DateTime(2026, 6, 15, 12);

  test('a backup is due when none was made or the last is over 7 days old', () async {
    final settings = SettingsProvider();
    expect(settings.isBackupDue(now: now), isTrue);

    await settings.recordBackup(now.subtract(const Duration(days: 7)));
    expect(settings.isBackupDue(now: now), isFalse);

    await settings.recordBackup(now.subtract(const Duration(days: 7, minutes: 1)));
    expect(settings.isBackupDue(now: now), isTrue);
  });

  test('Later hides the reminder for one day, even after a restart', () async {
    await SettingsProvider().snoozeBackupReminder(now: now);

    final restarted = SettingsProvider();
    await restarted.loadSettings();
    expect(restarted.isBackupDue(now: now.add(const Duration(hours: 23))), isFalse);
    expect(restarted.isBackupDue(now: now.add(const Duration(hours: 25))), isTrue);
  });

  testWidgets('the card shows only when there is data, and Later hides it', (tester) async {
    final settings = SettingsProvider();
    final customers = CustomerProvider();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: customers),
        ChangeNotifierProvider(create: (_) => VisitProvider()),
      ],
      child: const MaterialApp(home: Scaffold(body: BackupReminderCard())),
    ));
    expect(find.text('Back up your data'), findsNothing);

    await tester.runAsync(() async {
      await CustomerDao().insert(const Customer(name: 'Asha', createdDate: '2026-01-01'));
      await customers.loadCustomers();
    });
    await tester.pump();
    expect(find.text('Back up your data'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Later'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.text('Back up your data'), findsNothing);
  });
}
