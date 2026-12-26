import 'package:beauty_parlour/app.dart';
import 'package:beauty_parlour/core/providers/app_lock_provider.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/core/providers/category_provider.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/dashboard_provider.dart';
import 'package:beauty_parlour/core/providers/expense_provider.dart';
import 'package:beauty_parlour/core/providers/package_provider.dart';
import 'package:beauty_parlour/core/providers/reminder_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'new_visit.dart';

/// Starts the whole app on a phone-sized screen and waits for the splash
/// screen to finish.
Future<void> openWholeApp(WidgetTester tester, SettingsProvider settings,
    [AppLockProvider? lock]) async {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(providers: [
    ChangeNotifierProvider.value(value: settings),
    ChangeNotifierProvider.value(value: lock ?? AppLockProvider()),
    ChangeNotifierProvider(create: (_) => CustomerProvider()),
    ChangeNotifierProvider(create: (_) => CategoryProvider()),
    ChangeNotifierProvider(create: (_) => ExpenseProvider()),
    ChangeNotifierProvider(create: (_) => ServiceProvider()),
    ChangeNotifierProvider(create: (_) => VisitProvider()),
    ChangeNotifierProvider(create: (_) => PackageProvider()),
    ChangeNotifierProvider(create: (_) => DashboardProvider()),
    ChangeNotifierProvider(create: (_) => AppointmentProvider()),
    ChangeNotifierProvider(create: (_) => ReminderProvider()),
  ], child: const BeautyParlourApp()));
  await tester.pump(const Duration(seconds: 3));
  await settleApp(tester);
}
