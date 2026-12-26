import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/brand.dart';
import 'package:beauty_parlour/core/models/setup_step.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/dashboard/dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

Future<SettingsProvider> _load() async {
  final settings = SettingsProvider();
  await settings.loadSettings();
  return settings;
}

void main() {
  useTestDatabase();

  test('only a new, empty install is set up', () async {
    expect(await (await _load()).pendingSetup(), SetupStep.welcome);

    // It goes on after the app was closed, although the name is saved by then.
    final settings = await _load();
    await settings.updateSetting('parlour_name', 'Glow');
    await settings.saveSetupStep(SetupStep.safety);
    expect(await (await _load()).pendingSetup(), SetupStep.safety);
    await settings.saveSetupStep(null);
    expect(await (await _load()).pendingSetup(), isNull);
  });

  test('an install that was in use before is not set up', () async {
    await SettingsDao().setSetting('parlour_name', Brand.firstParlourSettings['parlour_name']!);
    expect(await (await _load()).pendingSetup(), isNull);
    await SettingsDao().deleteSetting('parlour_name');
    await addBillCustomer(); // never gave the parlour a name
    expect(await (await _load()).pendingSetup(), isNull);
  });

  test('a restored backup is not set up', () async {
    await addBill();
    final file = jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;
    final db = await AppDatabase.instance.database;
    for (final table in ['payments', 'visit_services', 'visits', 'customers']) {
      await db.delete(table);
    }
    final settings = await _load();
    await settings.saveSetupStep(SetupStep.details);
    expect(await settings.pendingSetup(), SetupStep.details);
    await BackupService().importData(file);
    expect(await (await _load()).pendingSetup(), isNull);
  });

  testWidgets('a new parlour goes from the first screen to the home screen', (tester) async {
    final settings = (await tester.runAsync(_load))!;
    await openWholeApp(tester, settings);
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await settleApp(tester);
    }

    await tap('Set Up a New Parlour');
    expect(find.text('Step 1 of 3'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone Number'), '12');
    await tap('Next');
    expect(find.text('Enter the name of your parlour'), findsOneWidget);
    expect(find.textContaining('Enter a full phone number'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Parlour Name *'), ' Glow ');
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone Number'), '+91 98765-43210');
    await tap('Next');
    expect(find.text('Step 2 of 3'), findsOneWidget);
    expect(settings.parlourName, 'Glow');

    // The phone's Back button returns to what was typed.
    await tester.binding.handlePopRoute();
    await settleApp(tester);
    expect(find.text('Step 1 of 3'), findsOneWidget);
    expect(find.text(' Glow '), findsOneWidget);
    await tap('Next');
    await tap('Skip');
    expect(find.text('Step 3 of 3'), findsOneWidget);
    await tap('Skip and Start');
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(await tester.runAsync(settings.pendingSetup), isNull);
    expect(tester.takeException(), isNull);
  });
}
