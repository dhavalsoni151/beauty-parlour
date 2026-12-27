import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/providers/app_lock_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/services/fingerprint.dart';
import 'package:beauty_parlour/features/security/pin_lock_screen.dart';
import 'package:beauty_parlour/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/new_visit.dart';
import 'support/test_database.dart';

class _FakeFingerprint extends Fingerprint {
  bool ready = true;
  bool matches = true;
  int asked = 0;

  @override
  Future<bool> isReady() async => ready;

  @override
  Future<bool> check({required String reason, required String cancel}) async {
    asked++;
    return matches;
  }
}

void main() {
  useTestDatabase();
  late _FakeFingerprint finger;
  setUp(() {
    Fingerprint.instance = finger = _FakeFingerprint();
    addTearDown(() => Fingerprint.instance = const Fingerprint());
  });

  Future<(SettingsProvider, AppLockProvider)> open(WidgetTester tester, Widget screen,
      {bool use = true}) async {
    final settings = SettingsProvider();
    final lock = AppLockProvider();
    await tester.runAsync(() async {
      await settings.setPin('1234');
      if (use) await settings.setUsesFingerprint(true);
    });
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: lock),
      ],
      child: MaterialApp(home: screen),
    ));
    await tester.pump();
    return (settings, lock);
  }

  void comeBack(WidgetTester tester, {required bool fromAnotherApp}) {
    for (final state in [
      AppLifecycleState.inactive,
      if (fromAnotherApp) ...[
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
      ],
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  testWidgets('a matching fingerprint opens the app', (tester) async {
    final (_, lock) = await open(tester, const PinLockScreen());
    expect((finger.asked, lock.isLocked), (1, false));
  });

  testWidgets('after another choice the PIN is there, and it asks again only later',
      (tester) async {
    finger.matches = false;
    final (_, lock) = await open(tester, const PinLockScreen());
    comeBack(tester, fromAnotherApp: false); // Android's own question closed
    await tester.pump();
    expect((finger.asked, lock.isLocked), (1, true));
    expect(find.text('Enter PIN'), findsOneWidget);
    comeBack(tester, fromAnotherApp: true);
    await tester.pump();
    expect(finger.asked, 2);
    finger.matches = true;
    await tester.tap(find.text('Use Fingerprint'));
    await tester.pump();
    expect(lock.isLocked, isFalse);
  });

  testWidgets('it is never asked for unless it was turned on', (tester) async {
    final (_, lock) = await open(tester, const PinLockScreen(), use: false);
    expect((finger.asked, lock.isLocked), (0, true));
    expect(find.text('Use Fingerprint'), findsNothing);
  });

  testWidgets('turning it on needs a fingerprint that matches', (tester) async {
    final (settings, _) = await open(tester, const SettingsScreen(), use: false);
    final row = find.widgetWithText(SwitchListTile, 'Unlock With Fingerprint');
    await tester.scrollUntilVisible(row, 300);
    await tester.pumpAndSettle();
    Future<void> tap() async {
      await tester.tap(row);
      await settleApp(tester);
    }

    finger.ready = false;
    await tap();
    expect(find.textContaining('Add a fingerprint'), findsOneWidget);
    finger
      ..ready = true
      ..matches = false;
    await tap();
    expect(settings.usesFingerprint, isFalse);
    finger.matches = true;
    await tap();
    expect(settings.usesFingerprint, isTrue);
  });

  test('it goes with the PIN and stays out of backups', () async {
    final settings = SettingsProvider();
    await settings.setUsesFingerprint(true);
    expect(settings.usesFingerprint, isFalse, reason: 'there is no PIN');
    await settings.setPin('1234');
    expect(settings.usesFingerprint, isTrue);
    final saved = (await BackupService().exportAllData())['settings'] as List;
    expect([for (final r in saved) r['key']], isNot(contains('fingerprint_unlock')));
    await settings.disablePin();
    await settings.setPin('1234');
    expect(settings.usesFingerprint, isFalse);
  });
}
