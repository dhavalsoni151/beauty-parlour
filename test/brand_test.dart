import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/brand.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/splash/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

const _priyanka = 'Priyanka Beauty Parlour';

Future<Brand> _brand() async {
  final settings = SettingsProvider();
  await settings.loadSettings();
  return settings.brand;
}

Future<Map<String, dynamic>> _backup({int? version, bool stored = false}) async {
  await addBill(paid: 400);
  final file =
      jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;
  if (version != null) file['schemaVersion'] = file['version'] = version;
  if (stored) (file['settings'] as List).add({'key': 'parlour_name', 'value': 'Glow Studio'});
  return file;
}

void main() {
  useTestDatabase();

  test('a new install belongs to no parlour', () async {
    final brand = await _brand();
    expect([brand.name, brand.logoAsset], [Brand.defaultName, null]);
  });

  group('updating from version 10', () {
    Future<void> update() async {
      await (await AppDatabase.instance.database).execute('PRAGMA user_version = 10');
      await AppDatabase.instance.close();
    }

    test('keeps the name, logo and colours that were fixed in the app', () async {
      await update();
      final brand = await _brand();
      expect([brand.name, brand.logoAsset], [_priyanka, 'assets/images/logo.png']);
      expect([brand.primary, brand.secondary, brand.accent], [0xFFE91E8C, 0xFF9C27B0, 0xFFFFB300]);
      final stored = await SettingsDao().getSettings();
      expect(stored, containsPair('brand_primary', 'E91E8C'));
    });

    test('keeps a name that was changed', () async {
      await SettingsDao().setSetting('parlour_name', 'Glow Studio');
      await update();
      expect((await _brand()).name, 'Glow Studio');
    });
  });

  group('restoring', () {
    test('an old backup without a name gives it the first parlour\'s', () async {
      await BackupService().importData(await _backup(version: 10));
      final brand = await _brand();
      expect([brand.name, brand.logoAsset], [_priyanka, isNotNull]);
    });

    test('an old backup with a name keeps it', () async {
      await BackupService().importData(await _backup(version: 10, stored: true));
      expect((await _brand()).name, 'Glow Studio');
    });

    test('a new backup never becomes the first parlour\'s', () async {
      await BackupService().importData(await _backup());
      expect((await _brand()).name, Brand.defaultName);
    });

    test('a new backup keeps its branding', () async {
      await SettingsDao().setSetting('brand_primary', '00796B');
      await SettingsDao().setSetting('brand_tagline', 'Hair and skin');
      await BackupService().importData(await _backup(stored: true));
      final brand = await _brand();
      expect([brand.name, brand.tagline, brand.primary], ['Glow Studio', 'Hair and skin', 0xFF00796B]);
    });
  });

  test('empty or damaged settings fall back to the defaults', () {
    final brand = Brand.fromSettings({'parlour_name': '  ', 'brand_primary': 'pink'});
    expect([brand.name, brand.primary], [Brand.defaultName, Brand.defaultPrimary]);
  });

  for (final (label, stored) in [('its own', Brand.firstParlourSettings), ('neutral', <String, String>{})]) {
    testWidgets('the splash screen shows $label branding', (tester) async {
      final settings = SettingsProvider();
      await tester.runAsync(() async {
        for (final MapEntry(:key, :value) in stored.entries) {
          await SettingsDao().setSetting(key, value);
        }
        await settings.loadSettings();
      });
      await tester.pumpWidget(ChangeNotifierProvider.value(
          value: settings, child: const MaterialApp(home: SplashScreen())));
      expect(find.text(stored.isEmpty ? Brand.defaultName : _priyanka), findsOneWidget);
      expect(find.byType(Image), stored.isEmpty ? findsNothing : findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
