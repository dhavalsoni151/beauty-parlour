import 'dart:async';
import 'dart:typed_data';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/core/providers/category_provider.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/dashboard_provider.dart';
import 'package:beauty_parlour/core/providers/expense_provider.dart';
import 'package:beauty_parlour/core/providers/load_state.dart';
import 'package:beauty_parlour/core/providers/package_provider.dart';
import 'package:beauty_parlour/core/providers/reminder_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:beauty_parlour/features/appointments/appointment_form_screen.dart';
import 'package:beauty_parlour/features/appointments/appointments_screen.dart';
import 'package:beauty_parlour/features/customers/customer_form_screen.dart';
import 'package:beauty_parlour/features/customers/customer_profile_screen.dart';
import 'package:beauty_parlour/features/customers/customers_list_screen.dart';
import 'package:beauty_parlour/features/expenses/expense_form_screen.dart';
import 'package:beauty_parlour/features/cash_closing/cash_closing_screen.dart';
import 'package:beauty_parlour/features/expenses/expenses_screen.dart';
import 'package:beauty_parlour/features/packages/package_form_screen.dart';
import 'package:beauty_parlour/features/packages/packages_screen.dart';
import 'package:beauty_parlour/features/payments/pending_payments_screen.dart';
import 'package:beauty_parlour/features/reminders/reminders_screen.dart';
import 'package:beauty_parlour/features/reports/reports_home_screen.dart';
import 'package:beauty_parlour/features/services/categories_screen.dart';
import 'package:beauty_parlour/features/services/service_types_screen.dart';
import 'package:beauty_parlour/features/services/services_screen.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:beauty_parlour/features/visits/visit_detail_screen.dart';
import 'package:beauty_parlour/shared/widgets/load_and_save.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

/// Makes everything that reads [table] fail, until [_repair].
Future<void> _break(String table) async =>
    (await AppDatabase.instance.database).execute('ALTER TABLE $table RENAME TO broken');

Future<void> _repair(String table) async =>
    (await AppDatabase.instance.database).execute('ALTER TABLE broken RENAME TO $table');

Future<int> _count(String table) async =>
    (await (await AppDatabase.instance.database).query(table)).length;

void main() {
  useTestDatabase();

  group('a provider that cannot load', () {
    final loads = <String, (String, LoadState Function(), Future<void> Function(LoadState))>{
      'customers': ('customers', CustomerProvider.new, (p) => (p as CustomerProvider).loadCustomers()),
      'categories': ('categories', CategoryProvider.new, (p) => (p as CategoryProvider).loadCategories()),
      'services': ('services', ServiceProvider.new, (p) => (p as ServiceProvider).loadServices()),
      'visits': ('visits', VisitProvider.new, (p) => (p as VisitProvider).loadVisits()),
      'pending payments': ('visits', VisitProvider.new, (p) => (p as VisitProvider).loadPendingVisits()),
      'appointments': ('appointments', AppointmentProvider.new, (p) => (p as AppointmentProvider).loadAppointments()),
      'upcoming': ('appointments', AppointmentProvider.new, (p) => (p as AppointmentProvider).loadUpcomingAppointments()),
      'expenses': ('expenses', ExpenseProvider.new, (p) => (p as ExpenseProvider).loadExpenses()),
      'expense categories': ('expense_categories', ExpenseProvider.new, (p) => (p as ExpenseProvider).loadCategories()),
      'packages': ('packages', PackageProvider.new, (p) => (p as PackageProvider).loadPackages()),
      'dashboard': ('payments', DashboardProvider.new, (p) => (p as DashboardProvider).loadDashboard()),
      'reminders': ('reminders', ReminderProvider.new, (p) => (p as ReminderProvider).search()),
    };
    for (final MapEntry(key: name, value: (table, create, load)) in loads.entries) {
      test('stops loading, reports it, and works after a retry: $name', () async {
        final provider = create();
        await _break(table);
        await load(provider);
        expect((provider.isLoading, provider.loadFailed), (false, true));
        await _repair(table);
        await provider.retry();
        expect((provider.isLoading, provider.loadFailed), (false, false));
      });
    }

    test('is not hidden by another list that loads', () async {
      final provider = ExpenseProvider();
      await _break('expense_categories');
      await provider.loadCategories();
      await _repair('expense_categories');
      await provider.loadExpenses();
      expect(provider.loadFailed, isTrue);
    });

    test('does not make a saved change look like it failed', () async {
      // A damaged row that can't be read, so the refresh after saving fails.
      await (await AppDatabase.instance.database).insert('customers',
          {'name': Uint8List(3), 'is_active': 1, 'created_date': billDate});
      final provider = CustomerProvider();
      await provider.addCustomer(const Customer(name: 'Asha', createdDate: billDate));
      expect(provider.loadFailed, isTrue);
      expect(await _count('customers'), 2);
    });
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => CustomerProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => ServiceProvider()),
        ChangeNotifierProvider(create: (_) => VisitProvider()),
        ChangeNotifierProvider(create: (_) => AppointmentProvider()),
        ChangeNotifierProvider(create: (_) => ExpenseProvider()),
        ChangeNotifierProvider(create: (_) => PackageProvider()),
        ChangeNotifierProvider(create: (_) => ReminderProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
      ],
      child: MaterialApp(home: screen),
    ));
    await settle(tester);
  }

  group('a screen that cannot load offers Retry', () {
    final screens = <String, (String, Widget)>{
      'customers': ('customers', const CustomersListScreen()),
      'customer profile': ('reminders', const CustomerProfileScreen(customerId: 1)),
      'edit customer': ('customers', const CustomerFormScreen(customerId: 1)),
      'bill': ('write_offs', const VisitDetailScreen(visitId: 1)),
      'new visit': ('services', const NewVisitScreen()),
      'pending payments': ('visits', const PendingPaymentsScreen()),
      'appointments': ('appointments', const AppointmentsScreen()),
      'new appointment': ('customers', const AppointmentFormScreen()),
      'cash closing': ('cash_closings', const CashClosingScreen()),
      'expenses': ('expenses', const ExpensesScreen()),
      'expense form': ('expense_categories', const ExpenseFormScreen()),
      'packages': ('packages', const PackagesScreen()),
      'package form': ('services', const PackageFormScreen()),
      'reminders': ('reminders', const RemindersScreen()),
      'reports': ('payments', const ReportsHomeScreen()),
      'categories': ('categories', const CategoriesScreen()),
      'service types': ('service_types', const ServiceTypesScreen(categoryId: 1)),
      'services': ('services', const ServicesScreen()),
    };
    for (final MapEntry(key: name, value: (table, screen)) in screens.entries) {
      testWidgets(name, (tester) async {
        await tester.runAsync(() async {
          await addBill(paid: 400);
          await _break(table);
        });
        await open(tester, screen);
        expect(find.text('Could Not Load'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.runAsync(() => _repair(table));
        await tester.tap(find.text('Retry'));
        await settle(tester);
        expect(find.text('Could Not Load'), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });
    }
  });

  group('a save that fails', () {
    testWidgets('on a form shows a message and keeps what was typed', (tester) async {
      await tester.runAsync(() => failOn('INSERT ON customers'));
      await open(tester, const CustomerFormScreen());
      await tester.enterText(find.byType(TextFormField).first, 'Asha');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Customer'));
      await settle(tester);
      expect(find.text('The customer could not be saved. Please try again.'), findsOneWidget);
      expect(find.text('Asha'), findsOneWidget);
    });

    testWidgets('in a dialog shows a message on top and keeps what was typed', (tester) async {
      await tester.runAsync(() => failOn('INSERT ON categories'));
      await open(tester, const CategoriesScreen());
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Hair');
      await tester.tap(find.text('Add'));
      await settle(tester);
      expect(find.text('Your changes could not be saved. Please try again.'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Hair'), findsOneWidget);

      await tester.runAsync(
          () async => (await AppDatabase.instance.database).execute('DROP TRIGGER fail'));
      await tester.tap(find.text('Add'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(await tester.runAsync(() => _count('categories')), 1);
    });

    testWidgets('is not run twice by a double tap', (tester) async {
      var saves = 0;
      final done = Completer<bool>();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: DialogSaveButton(
              label: 'Add',
              onSave: () {
                saves++;
                return done.future;
              }),
        ),
      ));
      await tester.tap(find.text('Add'));
      await tester.tap(find.text('Add'));
      expect(saves, 1);
      done.complete(false);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      expect(saves, 2, reason: 'it can be tried again after a failure');
    });

    testWidgets('for a known reason shows that reason', (tester) async {
      await tester.runAsync(() =>
          CategoryDao().insert(Category(name: 'Hair', createdDate: billDate)));
      await open(tester, const CategoriesScreen());
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'hair');
      await tester.tap(find.text('Add'));
      await settle(tester);
      expect(find.textContaining('already exists'), findsOneWidget);
    });

    testWidgets('an expense that cannot be found is never saved as a new one', (tester) async {
      await open(tester, const ExpenseFormScreen(expenseId: 99));
      expect(find.text('Could Not Load'), findsOneWidget);
      expect(find.text('Save Changes'), findsNothing);
    });

    testWidgets('an appointment that cannot be found is never saved as a new one', (tester) async {
      await open(tester, const AppointmentFormScreen(appointmentId: 99));
      final save = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Save Appointment'));
      expect(save.onPressed, isNull);
    });
  });
}
