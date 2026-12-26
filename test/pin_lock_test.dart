import 'dart:convert';
import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/app_lock_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/services/backup_files.dart';
import 'package:beauty_parlour/core/utils/pin_hash.dart';
import 'package:beauty_parlour/features/security/pin_lock_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/test_database.dart';

/// SHA-256 of "1234", as stored by older versions.
const _oldHash = '03ac674216f3e15c761ee1a5e255f067953623c8b388b4459e13f978d7c846f4';

void main() {
  final tempDir = useTestDatabase();

  test('the hash matches the published PBKDF2-HMAC-SHA256 test values', () {
    String hex(int rounds) =>
        base64Decode(pbkdf2ForTest('password', base64Encode(utf8.encode('salt')), rounds))
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
    expect(hex(1), '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
    expect(hex(4096), 'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a');
  });

  test('the same PIN is stored differently each time', () async {
    final first = await hashPin('1234');
    expect(first, isNot(await hashPin('1234')));
    expect(await pinMatches('1234', first), isTrue);
    expect(await pinMatches('1235', first), isFalse);
  });

  test('a PIN from an older version still works and is stored safely afterwards', () async {
    await SettingsDao().setSetting('pin_hash', _oldHash);
    await SettingsDao().setSetting('pin_enabled', 'true');
    final settings = SettingsProvider();
    await settings.loadSettings();

    expect(await settings.checkPin('0000'), contains('Incorrect'));
    expect(await SettingsDao().getSetting('pin_hash'), _oldHash);
    expect(await settings.checkPin('1234'), isNull);
    expect(isOldPinHash((await SettingsDao().getSetting('pin_hash'))!), isFalse);
    expect(await settings.checkPin('1234'), isNull);
  });

  test('repeated wrong PINs have to wait, even after a restart', () async {
    var settings = SettingsProvider();
    await settings.setPin('1234');
    var now = DateTime(2026, 1, 1, 10);
    for (var i = 1; i < SettingsProvider.freeAttempts; i++) {
      expect(await settings.checkPin('0000', now: now), contains('Incorrect'));
    }
    expect(await settings.checkPin('0000', now: now), contains('30 seconds'));

    settings = SettingsProvider();
    await settings.loadSettings();
    now = now.add(const Duration(seconds: 29));
    expect(await settings.checkPin('1234', now: now), contains('Too many'));

    now = now.add(const Duration(seconds: 2));
    expect(await settings.checkPin('0000', now: now), contains('60 seconds'));
    now = now.add(const Duration(seconds: 61));
    expect(await settings.checkPin('1234', now: now), isNull);
    expect(await settings.checkPin('0000', now: now), contains('Incorrect'));
  });

  test('moving the clock back cannot lock the owner out for long', () async {
    final settings = SettingsProvider();
    await settings.setPin('1234');
    await settings.updateSetting('pin_locked_until', '2030-01-01T00:00:00.000');
    expect(await settings.checkPin('1234', now: DateTime(2026)), isNull);
  });

  group('backups', () {
    Future<void> addCustomer() => CustomerDao()
        .insert(const Customer(name: 'Asha', createdDate: '2026-01-01'));

    test('do not contain the PIN', () async {
      await SettingsProvider().setPin('1234');
      await SettingsDao().setSetting('parlour_name', 'My Parlour');
      final keys = ((await BackupService().exportAllData())['settings'] as List)
          .map((r) => r['key']);
      expect(keys, contains('parlour_name'));
      expect(keys.toSet().intersection(BackupService.deviceOnlySettings), isEmpty);
    });

    test('never change the PIN of the phone they are restored on', () async {
      await addCustomer();
      final file = await BackupService().exportAllData();
      // An older backup, made on a phone with a different PIN.
      file['settings'] = [
        {'key': 'pin_hash', 'value': _oldHash},
        {'key': 'pin_enabled', 'value': 'false'},
        {'key': 'parlour_name', 'value': 'Restored'},
      ];
      await SettingsProvider().setPin('9999');

      await BackupService().importData(file);

      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(settings.parlourName, 'Restored');
      expect(settings.isPinEnabled, isTrue);
      expect(await settings.checkPin('9999'), isNull);
    });

    test('do not switch on a lock on a phone without one', () async {
      await addCustomer();
      final file = await BackupService().exportAllData();
      file['settings'] = [
        {'key': 'pin_hash', 'value': _oldHash},
        {'key': 'pin_enabled', 'value': 'true'},
      ];
      await BackupService().importData(file);
      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(settings.isPinEnabled, isFalse);
    });
  });

  test('old backup files are removed, but nothing else', () async {
    final temporary = await Directory('${tempDir().path}/t').create();
    final documents = await Directory('${tempDir().path}/d').create();
    final files = BackupFiles(
        temporary: () async => temporary, documents: () async => documents);
    final fresh = await files.write(DateTime(2026, 1, 2, 3, 4), '{}');
    expect(fresh.uri.pathSegments.last, 'beauty_parlour_backup_20260102_0304.json');
    final old = File('${documents.path}/beauty_parlour_backup_20250101_0000.json')
      ..writeAsStringSync('{}')
      ..setLastModifiedSync(DateTime(2025));
    final other = File('${documents.path}/scanner.json')
      ..writeAsStringSync('x')
      ..setLastModifiedSync(DateTime(2025));

    await files.deleteOld();
    expect([fresh.existsSync(), old.existsSync(), other.existsSync()], [true, false, true]);
    await files.deleteOld(now: DateTime.now().add(const Duration(hours: 2)));
    expect(fresh.existsSync(), isFalse);
  });

  testWidgets('the lock screen shows an error, then unlocks', (tester) async {
    final settings = SettingsProvider();
    final lock = AppLockProvider();
    await tester.runAsync(() => settings.setPin('1234'));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: lock),
      ],
      child: const MaterialApp(home: PinLockScreen()),
    ));

    Future<void> enter(String pin, bool Function() done) async {
      for (final digit in pin.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      for (var i = 0; i < 300 && !done(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
    }

    final error = find.text('Incorrect PIN. Try again.');
    await enter('4321', () => error.evaluate().isNotEmpty);
    expect(error, findsOneWidget);
    expect(lock.isLocked, isTrue);
    await enter('1234', () => !lock.isLocked);
    expect(lock.isLocked, isFalse);
  });
}
