import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/app_feature.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/dashboard/dashboard_screen.dart';
import 'package:beauty_parlour/features/reports/reports_home_screen.dart';
import 'package:beauty_parlour/features/settings/settings_screen.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:beauty_parlour/shared/widgets/main_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

Future<void> _set(WidgetTester tester, Type screen, bool shown) async {
  final settings = tester.element(find.byType(screen)).read<SettingsProvider>();
  await tester.runAsync(() async {
    for (final feature in AppFeature.values) {
      await settings.setFeatureShown(feature, shown);
    }
  });
  await settleApp(tester);
}

void main() {
  useTestDatabase();

  test('a choice is kept, and an unknown name is ignored', () async {
    final settings = SettingsProvider();
    await settings.loadSettings();
    expect(AppFeature.values.every(settings.shows), isTrue);
    await settings.setFeatureShown(AppFeature.packages, false);
    await settings.setFeatureShown(AppFeature.expenses, false);
    await settings.setFeatureShown(AppFeature.packages, true);
    final again = SettingsProvider();
    await again.loadSettings();
    expect(again.hiddenFeatures, {AppFeature.expenses});
    // Written by a newer version of the app.
    await again.updateSetting('hidden_features', 'coupons,somethingNew');
    expect(again.hiddenFeatures, {AppFeature.coupons});
  });

  testWidgets('hidden features leave the reports, and come back', (tester) async {
    await tester.runAsync(() => addBill(date: DateTime.now().toIso8601String(), paid: 1000));
    await openScreen(tester, const ReportsHomeScreen());
    List<String> tabs() =>
        [for (final tab in tester.widgetList<Tab>(find.byType(Tab))) tab.text!];
    expect(tabs(), hasLength(10));
    await tester.tap(find.widgetWithText(Tab, 'Customers'));
    await settleApp(tester);
    expect(find.text('Lost Regular Customers'), findsOneWidget);

    await _set(tester, ReportsHomeScreen, false);
    expect(tabs(), ['Financial', 'Services', 'Customers', 'Busy Times']);
    // The same report stays open.
    expect(find.text('New customers'), findsOneWidget);
    expect(find.text('Lost Regular Customers'), findsNothing);
    await tester.tap(find.widgetWithText(Tab, 'Financial'));
    await settleApp(tester);
    expect(find.text('Net sales'), findsWidgets);
    expect(find.textContaining(RegExp('expenses|spent', caseSensitive: false)), findsNothing);
    expect(find.textContaining(RegExp('profit', caseSensitive: false)), findsNothing);

    await _set(tester, ReportsHomeScreen, true);
    expect(tabs(), hasLength(10));
    expect(tester.takeException(), isNull);
  });

  testWidgets('hidden features leave the home screen', (tester) async {
    await openScreen(tester, const DashboardScreen());
    const parts = ['Expenses', 'Profit', 'Birthdays', "Today's appointments", 'Packages This Month'];
    for (final part in parts) {
      expect(find.text(part, skipOffstage: false), findsWidgets, reason: part);
    }
    await _set(tester, DashboardScreen, false);
    for (final part in parts) {
      expect(find.text(part, skipOffstage: false), findsNothing, reason: part);
    }
    expect(find.text('Pending payments'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hidden features leave the menu and a new bill', (tester) async {
    await tester.runAsync(addParlourData);
    await openScreen(tester, const NewVisitScreen());
    await tester.tap(find.text('Asha'));
    await settleApp(tester);
    expect(find.text('Package'), findsOneWidget);
    await _set(tester, NewVisitScreen, false);
    expect(find.text('Package'), findsNothing);
    expect(find.text('Add New Service'), findsOneWidget);

    final settings = SettingsProvider();
    await tester.runAsync(settings.loadSettings);
    await tester.pumpWidget(ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp.router(
            routerConfig: GoRouter(routes: [
          GoRoute(path: '/', builder: (_, _) => const MainScaffold(child: SizedBox())),
        ]))));
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    for (final shown in ['Services', 'Pending', 'Settings', 'Backup']) {
      expect(find.text(shown), findsOneWidget);
    }
    for (final f in AppFeature.values) {
      expect(find.text(f.label), findsNothing);
    }
    // Reports takes the place of the appointments in the bottom bar.
    expect(find.text('Bookings'), findsNothing);
    expect(find.text('Add Expense'), findsNothing);
    expect(find.text('Reports'), findsOneWidget);
  });

  testWidgets('a feature is hidden in settings, and its records stay', (tester) async {
    await tester.runAsync(() => addParlourData(package: true));
    await openScreen(tester, const SettingsScreen());
    final packages = find.widgetWithText(SwitchListTile, 'Packages');
    await tester.scrollUntilVisible(packages, 300, scrollable: find.byType(Scrollable).first);
    await settleApp(tester);
    await tester.tap(packages);
    await settleApp(tester);
    expect(tester.widget<SwitchListTile>(packages).value, isFalse);
    expect(await tester.runAsync(() => PackageDao().getAll()), hasLength(1));
  });
}
