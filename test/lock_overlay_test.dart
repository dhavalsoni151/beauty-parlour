import 'package:beauty_parlour/core/providers/app_lock_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/search/search_screen.dart';
import 'package:beauty_parlour/features/security/pin_lock_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

void main() {
  useTestDatabase();

  // One test, because the app's router keeps its place between tests.
  testWidgets('the lock hides the app, and comes only after leaving it', (tester) async {
    final semantics = tester.ensureSemantics();
    final settings = SettingsProvider();
    final lock = AppLockProvider();
    await tester.runAsync(settings.loadSettings);
    await openWholeApp(tester, settings, lock);
    await tester.tap(find.text('Set Up a New Parlour'));
    await settleApp(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Parlour Name *'), 'Glow');
    for (final next in ['Next', 'Skip', 'Next']) {
      await tester.scrollUntilVisible(find.text(next), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text(next));
      await settleApp(tester);
    }

    // A PIN that was just chosen isn't asked for straight away.
    await tester.tap(find.text('Set a PIN'));
    await settleApp(tester);
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.text('1').last);
      await tester.pump();
    }
    for (var i = 0; i < 50 && !settings.isPinEnabled; i++) {
      await settleApp(tester);
    }
    await settleApp(tester);
    expect(settings.isPinEnabled, isTrue);
    expect(find.byType(PinLockScreen), findsNothing);
    await tester.tap(find.text('Next'));
    await settleApp(tester);
    await tester.tap(find.text('Skip and Start'));
    await settleApp(tester);

    const searchBox = 'Search customers, bills and services';
    await tester.tap(find.text(searchBox));
    await settleApp(tester);
    await tester.enterText(find.byType(TextField), 'Asha');
    await tester.pump(const Duration(seconds: 1));
    await settleApp(tester);
    expect(find.semantics.byValue('Asha'), findsOne);

    lock.lock();
    await settleApp(tester);
    expect(find.byType(PinLockScreen), findsOneWidget);
    expect(find.semantics.byValue('Asha'), findsNothing);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    await tester.binding.handlePopRoute();
    await settleApp(tester);

    // Back didn't close the screen behind the lock, and its text is kept.
    lock.unlock();
    await settleApp(tester);
    expect(find.byType(PinLockScreen), findsNothing);
    expect(find.byType(SearchScreen), findsOneWidget);
    expect(find.semantics.byValue('Asha'), findsOne);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
