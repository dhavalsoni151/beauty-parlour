import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/reminder_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/category_provider.dart';
import 'package:beauty_parlour/core/providers/reminder_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/dashboard/dashboard_screen.dart';
import 'package:beauty_parlour/features/reminders/reminders_screen.dart';
import 'package:beauty_parlour/shared/widgets/service_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

late int _hair, _skin, _cut, _facial, _arms;

/// Facial has a return time of 30 days and Rica Wax Full Arms of 20. Cut has none.
Future<void> _addServices() async {
  _hair = await CategoryDao().insert(Category(name: 'Hair', createdDate: billDate));
  _skin = await CategoryDao().insert(Category(name: 'Skin', createdDate: billDate));
  final wax = await ServiceTypeDao()
      .insert(ServiceType(categoryId: _skin, name: 'Rica Wax', createdDate: billDate));
  Future<int> add(int category, String name, {int? days, int? type}) => ServiceDao().insert(Service(
      categoryId: category,
      serviceTypeId: type,
      name: name,
      defaultPrice: 100,
      returnAfterDays: days,
      createdDate: billDate));
  _cut = await add(_hair, 'Cut');
  _facial = await add(_skin, 'Facial', days: 30);
  _arms = await add(_skin, 'Full Arms', days: 20, type: wax);
}

Future<int> _addCustomer(String name) =>
    CustomerDao().insert(Customer(name: name, createdDate: billDate));

Future<int> _visit(int customer, int daysAgo, List<int> services, {double total = 500}) async {
  final now = DateTime.now();
  final date = DateTime(now.year, now.month, now.day - daysAgo, 18).toIso8601String();
  return VisitDao().insertVisit(
    Visit(
      customerId: customer,
      visitDate: date,
      subtotal: total,
      discountType: DiscountType.fixed,
      discountValue: 0,
      discountAmount: 0,
      finalTotal: total,
      totalPaid: 0,
      pendingAmount: total,
      paymentStatus: PaymentStatus.pending,
      createdDate: date,
    ),
    [
      for (final id in services)
        VisitService(
            visitId: 0,
            serviceId: id,
            categoryId: id == _cut ? _hair : _skin,
            categoryNameSnapshot: '',
            serviceNameSnapshot: '$id',
            price: total,
            total: total),
    ],
    [],
  );
}

/// Who is due under the default rules, and for what.
Future<Map<String, String>> _due({int? category, int suppress = 0}) async => {
      for (final c in await ReminderDao().findCandidates(
          minDaysSinceVisit: 25,
          minAmount: 300,
          categoryId: category,
          suppressContactedWithinDays: suppress))
        c.customer.name: c.dueServiceNames,
    };

void main() {
  useTestDatabase();

  group('who is due', () {
    late int asha;
    setUp(() async {
      await _addServices();
      asha = await _addCustomer('Asha');
    });

    test('from the day the return time has passed, whatever the amount', () async {
      await _visit(asha, 29, [_facial], total: 100);
      expect(await _due(), isEmpty);
      await _visit(await _addCustomer('Bina'), 30, [_facial], total: 100);
      expect(await _due(), {'Bina': 'Facial'});
    });

    test('counted from the last time they had that service', () async {
      await _visit(asha, 90, [_facial, _arms]);
      await _visit(asha, 10, [_facial]);
      await _visit(asha, 1, [_cut]);
      expect(await _due(), {'Asha': 'Rica Wax Full Arms'});
      final due = await ReminderDao().findCandidates(minDaysSinceVisit: 25);
      expect(DateTime.now().difference(due.single.dueServices.single.lastDate).inDays, 90);
    });

    test('by the general rule when no service has a return time', () async {
      await _visit(asha, 25, [_cut]);
      expect(await _due(), isEmpty);
      await _visit(await _addCustomer('Bina'), 26, [_cut]);
      await _visit(await _addCustomer('Chitra'), 26, [_cut], total: 299);
      expect(await _due(), {'Bina': ''});
    });

    test('longest overdue service first', () async {
      await _visit(asha, 40, [_facial, _arms]);
      expect(await _due(), {'Asha': 'Rica Wax Full Arms and Facial'});
    });

    test('a category filter applies to the due service', () async {
      await _visit(asha, 40, [_facial]);
      await _visit(asha, 2, [_cut]);
      await _visit(await _addCustomer('Bina'), 40, [_cut]);
      expect(await _due(category: _skin), {'Asha': 'Facial'});
      expect(await _due(category: _hair), {'Bina': ''});
    });

    test('not for cancelled visits, inactive services or recent contact', () async {
      final visit = await _visit(asha, 40, [_facial]);
      await ReminderDao().insertReminder(
          Reminder(customerId: asha, reminderDate: DateTime.now().toIso8601String()));
      expect(await _due(suppress: 15), isEmpty);
      expect(await _due(), {'Asha': 'Facial'});

      final facial = (await ServiceDao().get(_facial))!;
      await ServiceDao().update(facial.copyWith(isActive: false));
      expect(await _due(), {'Asha': ''});
      await ServiceDao().update(facial);

      await VisitDao().cancelVisit(visit, 'Mistake');
      expect(await _due(), isEmpty);
    });
  });

  test('an upgrade from version 12 adds the return time', () async {
    await _addServices();
    final db = await AppDatabase.instance.database;
    await db.execute('ALTER TABLE services DROP COLUMN return_after_days');
    await db.execute('PRAGMA user_version = 12');
    await AppDatabase.instance.close();
    final facial = (await ServiceDao().get(_facial))!;
    expect(facial.returnAfterDays, isNull);
    await ServiceDao().update(facial.copyWith(returnAfterDays: 30));
    expect((await ServiceDao().get(_facial))!.returnAfterDays, 30);
  });

  testWidgets('the return time is set in the form, and a favourite stays one', (tester) async {
    late Service cut;
    await tester.runAsync(() async {
      await _addServices();
      cut = (await ServiceDao().get(_cut))!.copyWith(isFavorite: true);
      await ServiceDao().update(cut);
    });
    await openScreen(tester, Scaffold(body: Builder(
      builder: (context) {
        return TextButton(
          onPressed: () async {
            await context.read<CategoryProvider>().loadCategories();
            if (context.mounted) await showServiceDialog(context, existing: cut);
          },
          child: const Text('Edit'),
        );
      },
    )));
    await tester.tap(find.text('Edit'));
    await settleApp(tester);
    final field = find.widgetWithText(TextFormField, 'Return After (Optional)');
    await tester.enterText(field, '0');
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(find.text('Must be 1 or more'), findsOneWidget);
    await tester.enterText(field, '45');
    await tester.tap(find.text('Save'));
    await settleApp(tester);

    final saved = (await tester.runAsync(() => ServiceDao().get(_cut)))!;
    expect([saved.returnAfterDays, saved.isFavorite], [45, true]);
  });

  testWidgets('the Reminders screen and message name the due service', (tester) async {
    await tester.runAsync(() async {
      await _addServices();
      await _visit(await _addCustomer('Asha'), 40, [_facial]);
    });
    await openScreen(
        tester,
        ChangeNotifierProvider(
            create: (_) => ReminderProvider(), child: const RemindersScreen()));
    expect(find.textContaining('Due for Facial, last had '), findsOneWidget);
  });

  testWidgets('the home screen counts who is due and names the services', (tester) async {
    await tester.runAsync(() async {
      await _addServices();
      for (final name in ['Asha', 'Bina']) {
        await _visit(await _addCustomer(name), 40, [_facial]);
      }
      await _visit(await _addCustomer('Chitra'), 40, [_cut]);
      await _visit(await _addCustomer('Divya'), 3, [_facial]);
    });
    await openScreen(
        tester,
        ChangeNotifierProvider(
            create: (_) => ReminderProvider(), child: const DashboardScreen()));
    await tester.scrollUntilVisible(find.text('Due Now'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Due for: Facial (2)'), findsOneWidget);
    final bucket = find.ancestor(of: find.text('Due Now'), matching: find.byType(Column)).first;
    expect(find.descendant(of: bucket, matching: find.text('3')), findsOneWidget);
  });

  test('the message for a due service, and for anyone else', () async {
    final settings = SettingsProvider();
    ReminderCandidate candidate(List<DueService> due) => ReminderCandidate(
        customer: const CustomerInfo(id: 1, name: 'Asha'),
        lastVisitId: 1,
        lastVisitDate: DateTime(2026, 1, 15),
        daysSinceVisit: 40,
        dueServices: due);
    final provider = ReminderProvider();
    expect(
        provider.renderMessage(candidate([DueService('Facial', DateTime(2026))]), settings: settings),
        contains("It's time for your next Facial."));
    expect(provider.renderMessage(candidate([]), settings: settings), contains("It's been 40 days"));
  });
}
