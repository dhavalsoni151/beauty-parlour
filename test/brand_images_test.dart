import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/brand.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/utils/fit_image.dart';
import 'package:beauty_parlour/features/settings/branding_screen.dart';
import 'package:beauty_parlour/shared/widgets/brand_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/new_visit.dart';
import 'support/test_database.dart';

Future<Uint8List> _image(int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(Rect.fromLTWH(0, 0, width / 2, height / 1), Paint());
  final image = await recorder.endRecording().toImage(width, height);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

Future<(int, int)> _sizeOf(Uint8List bytes) async {
  final image = (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
  return (image.width, image.height);
}

Future<SettingsProvider> _load() async {
  final settings = SettingsProvider();
  await settings.loadSettings();
  return settings;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final folder = useTestDatabase();

  test('an image is made small enough, but never larger', () async {
    expect(await _sizeOf(await fitImage(await _image(2000, 1000), maxSide: 512)), (512, 256));
    expect(await _sizeOf(await fitImage(await _image(40, 60), maxSide: 512)), (40, 60));
    await expectLater(fitImage(utf8.encode('not an image'), maxSide: 512),
        throwsA(isA<UserMessageException>()));
  });

  test('the logo and payment image are in a backup, and an upgrade adds the table', () async {
    final settings = await _load();
    final logo = await _image(20, 20);
    await settings.saveBranding(settings.brand.copyWith(name: 'Glow Studio', logo: () => logo));
    await settings.setPaymentCodeImage(await _image(30, 30));
    final file = jsonDecode(jsonEncode(await BackupService().exportAllData())) as Map<String, dynamic>;

    await settings.clearPaymentCodeImage();
    await settings.saveBranding(settings.brand.copyWith(logo: () => null));
    expect((await _load()).brand.hasLogo, isFalse);
    // The file needs a customer to count as a backup of this app.
    await BackupService().importData(file);
    final restored = await _load();
    expect(restored.brand.logo, logo);
    expect(restored.paymentCodeImage, isNotNull);

    final db = await AppDatabase.instance.database;
    await db.execute('DROP TABLE images');
    await db.execute('PRAGMA user_version = 20');
    await AppDatabase.instance.close();
    final upgraded = await _load();
    expect([upgraded.brand.name, upgraded.brand.hasLogo], ['Glow Studio', false]);
  });

  test('a payment image kept as a file before is copied into the database', () async {
    final old = File('${folder().path}/payment_scanner.png');
    await old.writeAsBytes(await _image(30, 30));
    await SettingsDao().setSetting('scanner_image_path', old.path);
    expect((await _load()).paymentCodeImage, isNotNull);
    expect(await SettingsDao().getSetting('scanner_image_path'), isNull);
    expect(old.existsSync(), isTrue);

    // One that is missing changes nothing.
    await (await _load()).clearPaymentCodeImage();
    await SettingsDao().setSetting('scanner_image_path', '${folder().path}/gone.png');
    expect((await _load()).paymentCodeImage, isNull);
  });

  testWidgets('the first parlour can replace its logo, or reset the look', (tester) async {
    late SettingsProvider settings;
    late Uint8List logo;
    await tester.runAsync(() async {
      for (final MapEntry(:key, :value) in Brand.firstParlourSettings.entries) {
        await SettingsDao().setSetting(key, value);
      }
      logo = await _image(1000, 1000);
      settings = await _load();
    });
    Future<void> open(Uint8List? picked) async {
      await openScreen(
          tester,
          ChangeNotifierProvider.value(
              value: settings,
              child: MaterialApp(
                  key: UniqueKey(), home: BrandingScreen(pickImage: () async => picked))));
    }

    await open(utf8.encode('not an image'));
    await tester.tap(find.text('Replace Logo'));
    await settleApp(tester);
    expect(find.textContaining('not an image'), findsOneWidget);

    await open(logo);
    await tester.enterText(find.widgetWithText(TextFormField, 'Parlour Name'), '');
    await tester.tap(find.text('Save Branding'));
    await settleApp(tester);
    expect(find.text('Enter your parlour\'s name'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Parlour Name'), 'Glow Studio');
    await tester.tap(find.text('Replace Logo'));
    await settleApp(tester);
    await tester.tap(find.text('Use This Logo'));
    await settleApp(tester);
    final shown = tester.widget<BrandLogo>(find.byType(BrandLogo)).brand;
    expect([shown.name, shown.logoAsset], ['Glow Studio', null]);
    expect(settings.brand.logo, isNull);
    await tester.tap(find.text('Save Branding'));
    await settleApp(tester);
    expect([settings.brand.name, settings.brand.logoAsset], ['Glow Studio', null]);
    expect(await tester.runAsync(() => _sizeOf(settings.brand.logo!)), (512, 512));

    await open(null);
    await tester.tap(find.text('Reset'));
    await settleApp(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Reset'));
    await settleApp(tester);
    expect(settings.brand.hasLogo, isTrue);
    await tester.tap(find.text('Save Branding'));
    await settleApp(tester);
    expect([settings.brand.name, settings.brand.hasLogo, settings.brand.primary],
        ['Glow Studio', false, Brand.defaultPrimary]);
  });
}
