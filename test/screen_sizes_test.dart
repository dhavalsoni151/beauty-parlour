import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/all_screens.dart';
import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

void main() {
  useTestDatabase();

  for (final (name, size, scale) in [
    ('a small phone with text at 200%', const Size(320, 640), 2.0),
    ('a phone on its side', const Size(740, 360), 1.0),
    ('a tablet', const Size(1280, 800), 1.0),
  ]) {
    testWidgets('every screen works on $name', (tester) async {
      final problems = await problemsOnEveryScreen(tester, size, scale);
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('every screen is easy to read in ${mode.name} with every colour', (tester) async {
      final problems = await problemsOnEveryScreen(
        tester,
        const Size(400, 850),
        1,
        contrastIn: mode,
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }

  testWidgets('a tablet shows a customer beside the list', (tester) async {
    await tester.runAsync(() => addBill(total: 700));
    final settings = SettingsProvider();
    await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow'));
    await tester.runAsync(settings.loadSettings);
    await openWholeApp(tester, settings);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/customers');
    await settleApp(tester);
    expect(find.text('Choose a Customer'), findsOneWidget);
    await tester.tap(find.text('Asha'));
    await settleApp(tester);
    expect(find.text('Still to pay'), findsOneWidget);
    expect(find.text('to pay'), findsOneWidget);

    await tester.tap(find.text('Receive'));
    await settleApp(tester);
    await tester.tap(find.text('Confirm'));
    await settleApp(tester);
    expect(find.text('Still to pay'), findsNothing);
    expect(find.text('to pay'), findsNothing, reason: 'the list is up to date too');
    expect(tester.takeException(), isNull);
  });
}
