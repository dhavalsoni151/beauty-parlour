import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/brand.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/theme/app_theme.dart';
import 'package:beauty_parlour/shared/widgets/brand_logo.dart';
import 'package:beauty_parlour/shared/widgets/upi_payment_code.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

void main() {
  useTestDatabase();

  testWidgets('the app is light until dark or the phone\'s own is chosen', (tester) async {
    final settings = SettingsProvider();
    await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow'));
    await tester.runAsync(settings.loadSettings);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await openWholeApp(tester, settings);
    Color background() =>
        Theme.of(tester.element(find.byType(Scaffold).last)).scaffoldBackgroundColor;
    expect(background(), AppColors.light.background, reason: 'even on a dark phone');

    GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/settings').ignore();
    await settleApp(tester);
    Future<void> choose(String name) async {
      await tester.tap(find.text('Light or Dark'));
      await settleApp(tester);
      await tester.tap(find.text(name).last);
      await settleApp(tester);
    }

    await choose('Dark');
    expect(background(), AppColors.dark.background);
    expect(await tester.runAsync(() => SettingsDao().getSetting('theme_mode')), 'dark');

    await choose('Same as the phone');
    expect(background(), AppColors.dark.background);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await settleApp(tester);
    expect(background(), AppColors.light.background);
    expect(tester.takeException(), isNull);
  });

  testWidgets('payment codes and logos stay on white in the dark', (tester) async {
    final settings = SettingsProvider();
    await tester.runAsync(() => settings.updateSetting('upi_id', 'glow@okbank'));
    final logo = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
        '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: settings,
      child: MaterialApp(
        theme: AppTheme.of(const Color(0xFFC2176F), Brightness.dark),
        home: Scaffold(
          body: Column(children: [
            const UpiPaymentCode(amount: 500, note: 'Bill 1'),
            SizedBox.square(
                dimension: 48,
                child: BrandLogo(brand: Brand.fromSettings(const {}, logo: logo), iconSize: 32)),
          ]),
        ),
      ),
    ));
    Finder onWhite(Finder child) => find.ancestor(
        of: child,
        matching: find.byWidgetPredicate((w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color == Colors.white));
    expect(onWhite(find.byType(QrCode)), findsOneWidget);
    expect(onWhite(find.byType(Image)), findsOneWidget);
    for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byType(UpiPaymentCode), matching: find.byType(Text)))) {
      expect(BrandPalette.contrast(text.style!.color!, Colors.white), greaterThanOrEqualTo(4.5),
          reason: text.data);
    }
  });
}
