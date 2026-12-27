import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'core/database/database.dart';
import 'core/l10n/l10n.dart';
import 'core/providers/customer_provider.dart';
import 'core/providers/category_provider.dart';
import 'core/providers/visit_provider.dart';
import 'core/providers/expense_provider.dart';
import 'core/providers/appointment_provider.dart';
import 'core/providers/settings_provider.dart';
import 'core/providers/app_lock_provider.dart';
import 'core/providers/dashboard_provider.dart';
import 'core/providers/package_provider.dart';
import 'core/providers/reminder_provider.dart';
import 'core/services/backup_files.dart';
import 'core/services/demo_mode.dart';
import 'core/services/notification_service.dart';
import 'core/services/safety_backup_service.dart';
import 'features/visits/unfinished_bill.dart';
import 'shared/widgets/photos.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const AppRoot());
}

/// The app and everything it has loaded. Going to the demo or back replaces it
/// all, so nothing loaded from one database is ever saved in the other.
class AppRoot extends StatelessWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: demoMode,
        builder: (context, isDemo, _) => MultiProvider(
          key: ValueKey(isDemo),
          providers: [
            // App-wide providers live above the router exactly once, so neither
            // the splash screen nor the app shell ever rebuilds MaterialApp or
            // runs without the providers it consumes.
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(create: (_) => AppLockProvider()),
            ChangeNotifierProvider(create: (_) => CustomerProvider()),
            ChangeNotifierProvider(create: (_) => CategoryProvider()),
            ChangeNotifierProvider(create: (_) => ServiceProvider()),
            ChangeNotifierProvider(create: (_) => VisitProvider()),
            ChangeNotifierProvider(create: (_) => AppointmentProvider()),
            ChangeNotifierProvider(create: (_) => ExpenseProvider()),
            ChangeNotifierProvider(create: (_) => DashboardProvider()),
            ChangeNotifierProvider(create: (_) => PackageProvider()),
            ChangeNotifierProvider(create: (_) => ReminderProvider()),
          ],
          child: const _StartupRoot(),
        ),
      );
}

/// Gates the single [BeautyParlourApp] instance: local database +
/// notifications initialize once, and business data loads right after —
/// without ever swapping MaterialApp.
class _StartupRoot extends StatefulWidget {
  const _StartupRoot();

  @override
  State<_StartupRoot> createState() => _StartupRootState();
}

class _StartupRootState extends State<_StartupRoot> {
  Future<void>? _localInitialization;

  Future<void> _initializeLocal(BuildContext context) async {
    final isDemo = demoMode.value;
    if (AppDatabase.instance.isDemo != isDemo) {
      // Lets anything the closed screens were still saving finish first.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await AppDatabase.instance.switchTo(demo: isDemo);
      UnfinishedBill.current.value = null;
      if (isDemo) await addDemoRecords();
    }
    await AppDatabase.instance.database;
    await NotificationService.instance.initialize();
    unawaited(BackupFiles().deleteOld().catchError(
        (Object e) => debugPrint('Removing old backup files failed: $e')));
    if (!isDemo) {
      unawaited(PhotoPicker.recover().catchError(
          (Object e) => debugPrint('Keeping the last photo failed: $e')));
    }
    unawaited(PhotoDao().deleteUnused(SafetyBackupService().all).catchError(
        (Object e) => debugPrint('Removing unused photos failed: $e')));
    if (!context.mounted) return;
    await context.read<SettingsProvider>().loadSettings();
    if (!context.mounted) return;
    // Android can drop reminders, for example when the app is updated.
    if (!isDemo) {
      unawaited(context.read<AppointmentProvider>().restoreReminders().catchError(
          (Object e) => debugPrint('Setting the reminders again failed: $e')));
    }
    await Future.wait([
      context.read<CustomerProvider>().loadCustomers(),
      context.read<CategoryProvider>().loadCategories(),
      context.read<ServiceProvider>().loadServices(),
      context.read<VisitProvider>().loadVisits(),
      context.read<ExpenseProvider>().loadExpenses(),
      context.read<PackageProvider>().loadPackages(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    _localInitialization ??= _initializeLocal(context);
    return FutureBuilder<void>(
      future: _localInitialization,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _ApplicationLoading();
        }
        if (snapshot.hasError) {
          return _ApplicationInitializationError(
            error: snapshot.error.toString(),
            onRetry: () => setState(() {
              _localInitialization = _initializeLocal(context);
            }),
          );
        }
        return const BeautyParlourApp();
      },
    );
  }
}

class _ApplicationLoading extends StatelessWidget {
  const _ApplicationLoading();

  @override
  Widget build(BuildContext context) {
    // The settings aren't loaded yet, so this goes with Android's start screen.
    return MaterialApp(
      darkTheme: ThemeData.dark(),
      home: const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

class _ApplicationInitializationError extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ApplicationInitializationError({
    required this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tr('Unable to initialize the application.\n{error}', {'error': error})),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: onRetry,
                  child: Text(tr('Retry')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
