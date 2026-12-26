import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/core/providers/category_provider.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/dashboard_provider.dart';
import 'package:beauty_parlour/core/providers/expense_provider.dart';
import 'package:beauty_parlour/core/providers/package_provider.dart';
import 'package:beauty_parlour/core/providers/reminder_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:beauty_parlour/core/services/notification_service.dart';
import 'package:beauty_parlour/core/services/safety_backup_service.dart';
import 'package:beauty_parlour/features/settings/backup_restore_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/test_database.dart';

class _SilentNotifications extends Fake implements NotificationService {
  @override
  Future<void> cancelAll() async {}
}

void main() {
  final tempDir = useTestDatabase();

  late SettingsProvider settings;
  late CustomerProvider customers;
  late SafetyBackupService safety;

  /// Lets real file and database work finish, then rebuilds the screen. Each
  /// await in the app needs its own turn, and a restore has many of them.
  Future<void> settle(WidgetTester tester, {Finder? until}) async {
    for (var i = 0; i < 300; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
      await tester.pump(const Duration(milliseconds: 50));
      if (i >= 20 && (until == null || until.evaluate().isNotEmpty)) return;
    }
  }

  /// Saves "Asha" as the safety copy, then leaves "Bina" as the current data.
  Future<void> openScreen(WidgetTester tester) async {
    settings = SettingsProvider();
    customers = CustomerProvider();
    safety = SafetyBackupService(baseDirectory: () async => tempDir());
    await tester.runAsync(() async {
      final dao = CustomerDao();
      await SettingsDao().setSetting('parlour_name', 'First Name');
      final id = await dao.insert(const Customer(name: 'Asha', createdDate: '2026-01-01'));
      await safety.save();
      await dao.update(Customer(id: id, name: 'Bina', createdDate: '2026-01-01'));
      await SettingsDao().setSetting('parlour_name', 'Second Name');
      await settings.loadSettings();
      await customers.loadCustomers();
    });
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: customers),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => ServiceProvider()),
        ChangeNotifierProvider(create: (_) => VisitProvider()),
        ChangeNotifierProvider(
            create: (_) => AppointmentProvider(notifications: _SilentNotifications())),
        ChangeNotifierProvider(create: (_) => ExpenseProvider()),
        ChangeNotifierProvider(create: (_) => PackageProvider()),
        ChangeNotifierProvider(create: (_) => ReminderProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
      ],
      child: MaterialApp(home: BackupRestoreScreen(safetyBackups: safety)),
    ));
    await settle(tester);
    await tester.ensureVisible(find.text('Undo Last Restore'));
    await tester.tap(find.text('Undo Last Restore'));
    await settle(tester);
  }

  testWidgets('undo restores data and refreshes settings without a restart', (tester) async {
    await openScreen(tester);
    expect(find.textContaining('1 customers and 0 visits'), findsOneWidget);

    await tester.tap(find.text('Undo Restore'));
    await settle(tester, until: find.text('What Was Restored'));
    expect(find.text('What Was Restored'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await settle(tester);

    expect(customers.allCustomers.single.name, 'Asha');
    expect(settings.parlourName, 'First Name');
    expect(find.text('Your previous data is back.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('cancelling the confirmation changes nothing', (tester) async {
    await openScreen(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);

    await tester.runAsync(customers.loadCustomers);
    expect(customers.allCustomers.single.name, 'Bina');
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a damaged file shows an error and changes nothing', (tester) async {
    await openScreen(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    await tester.runAsync(() async {
      final File copy = (await safety.latest())!;
      await copy.writeAsString('{"hello":"world"}');
    });

    await tester.tap(find.text('Undo Last Restore'));
    await settle(tester);

    expect(
        find.text('This file is not a Beauty Parlour backup. Your data has not been changed.'),
        findsOneWidget);
    await tester.runAsync(customers.loadCustomers);
    expect(customers.allCustomers.single.name, 'Bina');
  });
}
