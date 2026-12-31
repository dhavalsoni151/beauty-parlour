import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/customers/customer_groups_screen.dart';
import 'package:beauty_parlour/features/customers/customers_list_screen.dart';
import 'package:beauty_parlour/shared/widgets/main_scaffold.dart';
import 'package:beauty_parlour/features/appointments/appointment_form_screen.dart';
import 'package:beauty_parlour/features/campaigns/campaigns_screen.dart';
import 'package:beauty_parlour/features/search/search_screen.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

final _dao = CustomerGroupDao();

Future<int> _add(
  String name, {
  Set<int> groups = const {},
  bool active = true,
}) => CustomerDao().insert(
  Customer(name: name, createdDate: billDate, isActive: active),
  groups: groups,
);

void main() {
  useTestDatabase();

  test(
    'a group has its own name, and only active customers are counted',
    () async {
      final vip = await _dao.save('VIP');
      final bridal = await _dao.save('Bridal');
      await _add('Asha', groups: {vip, bridal});
      await _add('Bina', groups: {vip}, active: false);
      expect(
        [for (final g in await _dao.getAll()) (g.name, g.count)],
        [('Bridal', 1), ('VIP', 1)],
      );
      await expectLater(_dao.save('vip'), throwsA(isA<DuplicateException>()));
      await expectLater(
        _dao.save('VIP', id: bridal),
        throwsA(isA<DuplicateException>()),
      );
      expect(await _dao.save('Vip', id: vip), vip);
    },
  );

  test(
    'deleting a group keeps its customers, and their other groups',
    () async {
      final vip = await _dao.save('VIP');
      final bridal = await _dao.save('Bridal');
      final asha = await _add('Asha', groups: {vip, bridal});
      await _dao.delete(vip);
      expect((await CustomerDao().get(asha))?.name, 'Asha');
      expect(await _dao.getMemberships(), {
        asha: {bridal},
      });
    },
  );

  test('other changes to a customer leave their groups alone', () async {
    final vip = await _dao.save('VIP');
    final asha = await _add('Asha', groups: {vip});
    final provider = CustomerProvider();
    await provider.setActive(asha, false);
    expect(provider.groupsOf(asha), {vip});
    await provider.updateCustomer((await CustomerDao().get(asha))!, groups: {});
    expect(provider.groupsOf(asha), isEmpty);
  });

  test('the list shows one group, until that is deleted', () async {
    final vip = await _dao.save('VIP');
    await _add('Asha', groups: {vip});
    await _add('Bina');
    final provider = CustomerProvider();
    await provider.loadCustomers();
    provider.setGroup(vip);
    expect(provider.customers.map((c) => c.name), ['Asha']);
    expect(
      provider.allCustomers,
      hasLength(2),
      reason: 'choosing a customer is not limited',
    );
    await _dao.delete(vip);
    await provider.loadCustomers();
    expect(provider.customers, hasLength(2));
  });

  test('custom pricing tables exist at v32 and round-trip in a backup', () async {
    final db = await AppDatabase.instance.database;
    expect(AppDatabase.schemaVersion, 32);
    expect(
      await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name LIKE '%_service_prices'",
      ),
      hasLength(2),
    );

    final customer = await _add('Asha');
    final group = await _dao.save('VIP');
    final category = await CategoryDao().insert(
      Category(name: 'Hair', createdDate: billDate),
    );
    final service = await ServiceDao().insert(
      Service(
        categoryId: category,
        name: 'Cut',
        defaultPrice: 500,
        createdDate: billDate,
      ),
    );
    final now = DateTime.now().toIso8601String();

    await db.insert('customer_service_prices', {
      'customer_id': customer,
      'service_id': service,
      'custom_price': 400,
      'created_date': now,
      'updated_date': now,
    });
    await db.insert('group_service_prices', {
      'group_id': group,
      'service_id': service,
      'custom_price': 450,
      'created_date': now,
      'updated_date': now,
    });
    await expectLater(
      db.insert('customer_service_prices', {
        'customer_id': customer,
        'service_id': service,
        'custom_price': -1,
        'created_date': now,
        'updated_date': now,
      }),
      throwsA(anything),
    );

    final backup = await BackupService().exportAllData();
    expect(backup['customer_service_prices'], hasLength(1));
    expect(backup['group_service_prices'], hasLength(1));
    await db.delete('customer_service_prices');
    await db.delete('group_service_prices');
    await BackupService().importData(backup);
    expect(
      await db.query('customer_service_prices', columns: ['custom_price']),
      [
        {'custom_price': 400},
      ],
    );
    expect(await db.query('group_service_prices', columns: ['custom_price']), [
      {'custom_price': 450},
    ]);

    await BackupService().importData(
      {...backup, 'schemaVersion': 31, 'version': 31}
        ..remove('customer_service_prices')
        ..remove('group_service_prices'),
    );
    expect(await db.query('customer_service_prices'), isEmpty);
    expect(await db.query('group_service_prices'), isEmpty);
  });

  test('upgrading a v31 database creates the custom pricing tables', () async {
    final db = await AppDatabase.instance.database;
    await db.execute('DROP TABLE IF EXISTS customer_service_prices');
    await db.execute('DROP TABLE IF EXISTS group_service_prices');
    await db.execute('PRAGMA user_version = 31');
    await AppDatabase.instance.close();

    final upgraded = await AppDatabase.instance.database;
    expect(
      await upgraded.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name LIKE '%_service_prices'",
      ),
      hasLength(2),
    );
  });

  test(
    'groups are in a backup, and older backups and databases have none',
    () async {
      final vip = await _dao.save('VIP');
      final asha = await _add('Asha', groups: {vip});
      final backup = await BackupService().exportAllData();
      await _dao.delete(vip);
      await BackupService().importData(backup);
      expect(await _dao.getMemberships(), {
        asha: {vip},
      });

      await BackupService().importData(
        {...backup, 'schemaVersion': 30, 'version': 30}
          ..remove('customer_groups')
          ..remove('customer_group_members'),
      );
      expect(await _dao.getAll(), isEmpty);
      expect(await CustomerDao().getAll(), hasLength(1));

      final db = await AppDatabase.instance.database;
      await db.execute('DROP TABLE customer_group_members');
      await db.execute('DROP TABLE customer_groups');
      await db.execute('PRAGMA user_version = 30');
      await AppDatabase.instance.close();
      await _dao.setMember(await _dao.save('VIP'), asha, true);
      expect((await _dao.getAll()).single.count, 1);
    },
  );

  testWidgets('a new customer is put in a new group, shown on their profile', (
    tester,
  ) async {
    final settings = SettingsProvider();
    await tester.runAsync(() async {
      await SettingsDao().setSetting('parlour_name', 'Glow');
      await settings.loadSettings();
    });
    await openWholeApp(tester, settings);
    final router = GoRouter.of(tester.element(find.byType(MainScaffold)));
    router.push('/customer/new').ignore();
    await settleApp(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Customer Name *'),
      'Asha',
    );
    await tester.tap(find.text('New Group'));
    await settleApp(tester);
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(find.text('Enter the name'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Name *'), 'VIP');
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'VIP'))
          .selected,
      isTrue,
    );
    expect(
      find.text('Asha'),
      findsOneWidget,
      reason: 'what was typed is still there',
    );
    await tester.tap(find.text('Add Customer'));
    await settleApp(tester);
    expect(await tester.runAsync(_dao.getMemberships), {
      1: {1},
    });
    router.push('/customer/1/profile').ignore();
    await settleApp(tester);
    expect(find.text('Groups'), findsOneWidget);
    expect(find.text('VIP'), findsOneWidget);
  });

  testWidgets('ticks are saved, and the list is limited to a group', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await _dao.save('VIP');
      await _add('Asha');
      await _add('Bina');
    });
    await openScreen(tester, const GroupMembersScreen(groupId: 1));
    await tester.tap(find.text('Bina'));
    await settleApp(tester);
    expect(find.textContaining('1 customer'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await openScreen(tester, const CustomersListScreen());
    expect(find.text('Asha'), findsOneWidget);
    await tester.tap(find.text('VIP'));
    await settleApp(tester);
    expect(find.text('Asha'), findsNothing);
    expect(find.text('Bina'), findsOneWidget);
    await tester.tap(find.text('Everyone'));
    await settleApp(tester);
    expect(find.text('Asha'), findsOneWidget);
  });

  testWidgets('a group is deleted after asking', (tester) async {
    await tester.runAsync(() => _dao.save('VIP'));
    await openScreen(tester, const CustomerGroupsScreen());
    await tester.tap(find.byTooltip('More for VIP'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete VIP?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await settleApp(tester);
    expect(find.text('No Groups Yet'), findsOneWidget);
  });

  group('groups tell customers with the same name apart', () {
    Future<void> addTwo(WidgetTester tester) => tester.runAsync(() async {
      final vip = await _dao.save('VIP');
      final bridal = await _dao.save('Bridal');
      await CustomerDao().insert(
        const Customer(name: 'Asha', phone: '9825012345', createdDate: billDate),
        groups: {vip, bridal},
      );
      await _add('Asha', groups: {vip});
      await _add('Asha');
    });

    for (final (name, screen) in [
      ('customer list', const CustomersListScreen()),
      ('new bill', const NewVisitScreen()),
      ('search', const SearchScreen()),
      ('festival messages', const CampaignsScreen()),
      ('group members', const GroupMembersScreen(groupId: 1)),
    ]) {
      testWidgets('in: $name', (tester) async {
        await addTwo(tester);
        await openScreen(tester, screen);
        if (screen is SearchScreen) {
          await tester.enterText(find.byType(TextField), 'asha');
          await settleApp(tester);
        }
        expect(find.text('Asha'), findsNWidgets(3));
        expect(find.textContaining('9825012345 • Bridal, VIP'), findsOneWidget);
        expect(find.textContaining('VIP'), findsAtLeast(2));
        if (screen is NewVisitScreen) {
          await tester.tap(find.textContaining('9825012345 • Bridal, VIP'));
          await settleApp(tester);
          expect(find.text('Bridal, VIP'), findsOneWidget);
        }
      });
    }

    testWidgets('in: choosing for an appointment', (tester) async {
      await addTwo(tester);
      await openScreen(tester, const AppointmentFormScreen());
      await tester.tap(find.text('Choose Customer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('9825012345 • Bridal, VIP'));
      await settleApp(tester);
      expect(find.text('9825012345 • Bridal, VIP'), findsOneWidget);
    });
  });
}
