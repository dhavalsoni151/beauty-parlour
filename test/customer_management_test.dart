import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:beauty_parlour/features/customers/customer_form_screen.dart';
import 'package:beauty_parlour/features/customers/customer_profile_screen.dart';
import 'package:beauty_parlour/features/customers/customers_list_screen.dart';
import 'package:beauty_parlour/shared/widgets/customer_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

Future<int> _add(String name, {String? phone, bool active = true}) => CustomerDao()
    .insert(Customer(name: name, phone: phone, createdDate: billDate, isActive: active));

Future<List<Customer>> _all() => CustomerDao().getAll(activeOnly: false);

void main() {
  useTestDatabase();

  test('phone numbers match despite spacing and country code', () async {
    final id = await _add('Asha', phone: '98765 43210');
    await _add('No phone');
    await _add('Blank', phone: '');
    final dao = CustomerDao();
    for (final same in ['9876543210', '+91 98765-43210', '09876543210']) {
      expect((await dao.findByPhone(same))?.id, id, reason: same);
    }
    for (final other in ['', '  ', '9876543211', '43210']) {
      expect(await dao.findByPhone(other), isNull, reason: other);
    }
    expect(await dao.findByPhone('9876543210', exceptId: id), isNull);
  });

  test('inactive customers are never offered when choosing a customer', () async {
    await _add('Asha');
    await _add('Bina', active: false);
    final provider = CustomerProvider();
    await provider.loadCustomers();
    provider.setShowInactive(true);
    expect(provider.customers.map((c) => c.name), ['Bina']);
    expect(provider.allCustomers.map((c) => c.name), ['Asha']);
  });

  group('screens', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 25; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> open(WidgetTester tester, String location) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final router = GoRouter(initialLocation: location, routes: [
        GoRoute(path: '/', builder: (_, __) => const CustomersListScreen()),
        GoRoute(path: '/customer/new', builder: (_, __) => const CustomerFormScreen()),
        GoRoute(
            path: '/customer/:id/edit',
            builder: (_, s) => CustomerFormScreen(customerId: int.parse(s.pathParameters['id']!))),
        GoRoute(
            path: '/customer/:id/profile',
            builder: (_, s) => CustomerProfileScreen(customerId: int.parse(s.pathParameters['id']!))),
        GoRoute(
            path: '/dialog',
            builder: (_, __) => const Scaffold(body: _PickCustomer())),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => CustomerProvider()),
          ChangeNotifierProvider(create: (_) => VisitProvider()),
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await settle(tester);
    }

    testWidgets('an inactive customer is found and reactivated', (tester) async {
      await tester.runAsync(() async {
        await _add('Asha');
        await _add('Bina', active: false);
      });
      await open(tester, '/');
      expect(find.text('Asha'), findsOneWidget);
      expect(find.text('Bina'), findsNothing);

      await tester.tap(find.text('Inactive'));
      await settle(tester);
      expect(find.text('Asha'), findsNothing);
      await tester.tap(find.text('Bina'));
      await settle(tester);
      await tester.tap(find.text('Reactivate'));
      await settle(tester);
      expect(find.text('Reactivate'), findsNothing);
      expect((await tester.runAsync(_all))!.every((c) => c.isActive), isTrue);
    });

    Future<void> fillForm(WidgetTester tester, String name, String phone) async {
      await tester.enterText(find.byType(TextFormField).at(0), name);
      await tester.enterText(find.byType(TextFormField).at(1), phone);
    }

    testWidgets('a duplicate phone number warns, opens that customer, or saves', (tester) async {
      await tester.runAsync(() => _add('Asha', phone: '9876543210'));
      await open(tester, '/');
      await tester.tap(find.text('Add Customer'));
      await settle(tester);
      await fillForm(tester, 'Bina', '98765 43210');

      Future<void> save() async {
        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Customer'));
        await settle(tester);
      }

      await save();
      expect(find.text('9876543210 belongs to Asha.'), findsOneWidget);
      await tester.tap(find.text('Open Customer'));
      await settle(tester);
      expect(find.text('Billed'), findsOneWidget);
      expect((await tester.runAsync(_all)), hasLength(1));

      // Going back returns to the form with what was typed.
      GoRouter.of(tester.element(find.text('Billed'))).pop();
      await settle(tester);
      expect(find.text('Bina'), findsOneWidget);
      await save();
      await tester.tap(find.text('Save Anyway'));
      await settle(tester);
      expect((await tester.runAsync(_all))!.map((c) => c.name), ['Asha', 'Bina']);
    });

    testWidgets('editing without changing the number does not warn', (tester) async {
      final id = await tester.runAsync(() async {
        await _add('Asha', phone: '9876543210');
        return _add('Bina', phone: '9876543210');
      });
      await open(tester, '/');
      GoRouter.of(tester.element(find.text('Bina'))).push('/customer/$id/edit');
      await settle(tester);
      await tester.enterText(find.byType(TextFormField).at(0), 'Bina Shah');
      await tester.tap(find.text('Save Changes'));
      await settle(tester);
      expect((await tester.runAsync(_all))!.map((c) => c.name), ['Asha', 'Bina Shah']);
    });

    testWidgets('quick add can use and reactivate the existing customer', (tester) async {
      await tester.runAsync(() => _add('Asha', phone: '9876543210', active: false));
      await open(tester, '/dialog');
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      await fillForm(tester, 'Asha again', '9876543210');
      await tester.tap(find.text('Create'));
      await settle(tester);
      expect(find.textContaining('who is inactive'), findsOneWidget);
      await tester.tap(find.text('Reactivate and Use'));
      await settle(tester);
      expect(find.text('Picked Asha'), findsOneWidget);
      expect((await tester.runAsync(_all))!.single.isActive, isTrue);
    });

    testWidgets('a failed quick add says so and keeps what was typed', (tester) async {
      await tester.runAsync(() => failOn('INSERT ON customers'));
      await open(tester, '/dialog');
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      await fillForm(tester, 'Asha', '');
      await tester.tap(find.text('Create'));
      await settle(tester);
      expect(find.textContaining('could not be saved'), findsOneWidget);
      expect(find.text('Asha'), findsOneWidget);
    });
  });
}

class _PickCustomer extends StatefulWidget {
  const _PickCustomer();

  @override
  State<_PickCustomer> createState() => _PickCustomerState();
}

class _PickCustomerState extends State<_PickCustomer> {
  Customer? _picked;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () async {
          final picked = await showNewCustomerDialog(context);
          setState(() => _picked = picked);
        },
        child: Text(_picked == null ? 'Pick' : 'Picked ${_picked!.name}'),
      );
}
