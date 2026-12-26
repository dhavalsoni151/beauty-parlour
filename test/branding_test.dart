import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/theme/brand_colours.dart';
import 'package:beauty_parlour/shared/widgets/main_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

void main() {
  useTestDatabase();

  testWidgets('the whole app takes the chosen colour, once it is saved', (tester) async {
    final settings = SettingsProvider();
    await tester.runAsync(() async {
      await addParlourData();
      await settings.loadSettings();
    });
    await openWholeApp(tester, settings);
    Color shown() => Theme.of(tester.element(find.byType(MainScaffold, skipOffstage: false)))
        .colorScheme
        .primary;
    final before = shown();
    GoRouter.of(tester.element(find.byType(MainScaffold))).push('/branding');
    await settleApp(tester);

    Future<void> show(Finder finder) async {
      await tester.scrollUntilVisible(finder, 200,
          scrollable: find.descendant(
              of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
      await tester.pumpAndSettle();
    }

    await show(find.text('Teal'));
    await tester.tap(find.text('Teal'));
    await tester.pumpAndSettle();
    expect(shown(), before);
    await tester.tap(find.text('Save Branding'));
    await settleApp(tester);
    expect(shown(), Color(BrandColour.teal.value));

    // One of the parlour's own that is too light, and a code with a mistake.
    GoRouter.of(tester.element(find.byType(MainScaffold))).push('/branding');
    await settleApp(tester);
    await show(find.text('Your Own'));
    await tester.tap(find.text('Your Own'));
    await tester.pumpAndSettle();
    final code = find.widgetWithText(TextField, 'Colour Code');
    await show(code);
    await tester.enterText(code, 'FFD1E');
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter 6 letters'), findsOneWidget);
    await tester.enterText(code, 'FFD1E3');
    await tester.pumpAndSettle();
    await show(find.textContaining('uses a darker shade'));
    expect(find.textContaining('uses a darker shade'), findsOneWidget);
    await tester.tap(find.text('Save Branding'));
    await settleApp(tester);
    expect(shown(), isNot(const Color(0xFFFFD1E3)));
    final stored = await tester.runAsync(() => SettingsDao().getSettings());
    expect(stored, containsPair('brand_primary', 'FFD1E3'));
  });
}
