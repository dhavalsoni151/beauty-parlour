import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/dashboard_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/services/demo_mode.dart';
import 'package:beauty_parlour/core/services/notification_service.dart';
import 'package:beauty_parlour/features/dashboard/dashboard_screen.dart';
import 'package:beauty_parlour/features/security/pin_lock_screen.dart';
import 'package:beauty_parlour/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

/// Waits for the database, the splash screen and everything loaded after it.
Future<void> _start(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  final home = find.byType(DashboardScreen, skipOffstage: false);
  for (var i = 0; i < 100 && home.evaluate().isEmpty; i++) {
    await settleApp(tester);
  }
  expect(home, findsOneWidget);
  // The home screen's own loading, which would hold on to the database.
  while (tester.element(home).read<DashboardProvider>().isLoading) {
    await settleApp(tester);
  }
  await settleApp(tester);
}

void main() {
  final folder = useTestDatabase();
  tearDown(() async {
    demoMode.value = false;
    await AppDatabase.instance.switchTo(demo: false);
  });

  testWidgets('the demo never touches the real records', (tester) async {
    tester.view
      ..physicalSize = const Size(1200, 2600)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await SettingsDao().setSetting('parlour_name', 'Real Parlour');
      await addBillCustomer();
      await (SettingsProvider()).setPin('1234');
      await SettingsDao().setSetting('pin_enabled', 'false'); // opened without the PIN
    });
    final before = (await tester.runAsync(BackupService().exportAllData))!..remove('exported_at');

    await tester.pumpWidget(const AppRoot());
    await _start(tester);
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Leave Demo'), findsNothing);
    // From now on the PIN is on, so leaving the demo has to ask for it.
    await tester.runAsync(() => SettingsDao().setSetting('pin_enabled', 'true'));

    GoRouter router() => GoRouter.of(tester.element(find.byType(Scaffold).first));
    router().push('/settings');
    await settleApp(tester);
    await tester.scrollUntilVisible(find.text('See a Demo'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('See a Demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See a Demo'));
    await _start(tester);
    expect(find.text('Demo Parlour'), findsOneWidget);
    expect(find.text('Demo with made-up records'), findsOneWidget);
    // A screen reader reaches it too, although a page hides what is behind it.
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(find.semantics.byLabel('Leave Demo'), findsOne);
    semantics.dispose();
    expect(find.byType(PinLockScreen), findsNothing);

    // Work in the demo stays there, and it can't be backed up or restored.
    final names = await tester.runAsync(() async {
      await CustomerDao().insert(const Customer(name: 'Only Demo', createdDate: '2026-01-01'));
      return [for (final c in await CustomerDao().getAll()) c.name];
    });
    expect(names, hasLength(9));
    router().push('/backup-restore');
    await settleApp(tester);
    expect(find.text('Not in the Demo'), findsOneWidget);
    expect(find.text('Create Backup'), findsNothing);

    // Leaving works from any screen, and the PIN is asked for.
    await tester.tap(find.text('Leave Demo'));
    await _start(tester);
    expect(find.byType(PinLockScreen), findsOneWidget);
    expect(find.text('Leave Demo'), findsNothing);
    expect(AppDatabase.instance.isDemo, isFalse);
    expect(File('${folder().path}/demo.db').existsSync(), isFalse);
    final after = (await tester.runAsync(() async {
      await SettingsDao().setSetting('pin_enabled', 'false');
      return BackupService().exportAllData();
    }))!
      ..remove('exported_at');
    expect('$after', '$before');
    expect(tester.takeException(), isNull);
  });

  test('demo records are only added to the demo, with numbers nobody has', () async {
    await expectLater(addDemoRecords(), throwsStateError);
    expect(await CustomerDao().getAll(), isEmpty);

    await AppDatabase.instance.switchTo(demo: true);
    await addDemoRecords(now: DateTime(2026, 3, 1, 12));
    for (final c in await CustomerDao().getAll()) {
      expect(c.phone, matches(RegExp(r'^1\d{9}$')));
    }
    final (bills, owed) = await VisitDao().getPendingTotal();
    expect((bills, owed > 0), (8, true));

    // The next demo starts afresh.
    await AppDatabase.instance.switchTo(demo: true);
    expect(await CustomerDao().getAll(), isEmpty);
  });

  test('a demo appointment leaves the reminders of real ones alone', () async {
    demoMode.value = true;
    final messages = <String>[];
    final print = debugPrint;
    debugPrint = (text, {wrapWidth}) => messages.add('$text');
    final notifications = NotificationService.forTest();
    await notifications.cancelReminder(1);
    await notifications.scheduleAppointmentReminder(Appointment(
      id: 1,
      customerId: 1,
      serviceNameSnapshot: 'Haircut',
      appointmentDate: '2099-01-01',
      startTime: '10:00',
      reminderMinutesBefore: 30,
      createdDate: '2026-01-01',
    ));
    debugPrint = print;
    // Without a phone, reaching the notification plugin prints a failure.
    expect(messages, isEmpty);
  });

  testWidgets('the first steps are ticked off, and can be hidden', (tester) async {
    final settings = SettingsProvider();
    await tester.runAsync(() async {
      await SettingsDao().setSetting('parlour_name', 'Glow');
      await addBillCustomer();
      await settings.loadSettings();
    });
    await openWholeApp(tester, settings);
    expect(find.text('Getting started'), findsNothing, reason: 'not set up on this version');

    await tester.runAsync(() => settings.updateSetting('setup_step', 'done'));
    await tester.runAsync(() => tester
        .element(find.byType(DashboardScreen))
        .read<CustomerProvider>()
        .loadCustomers());
    await settleApp(tester);
    expect(find.text('Getting started'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget); // the customer

    await tester.tap(find.text('Hide'));
    await settleApp(tester);
    expect(find.text('Getting started'), findsNothing);
    final again = SettingsProvider();
    await tester.runAsync(again.loadSettings);
    expect(again.showsFirstSteps, isFalse);
  });
}
