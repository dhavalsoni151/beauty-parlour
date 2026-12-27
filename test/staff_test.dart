import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/staff.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

final _dao = StaffDao();

Future<int> _add(String name, {int? id, double commission = 0, bool active = true}) =>
    _dao.save(Staff(
        id: id, name: name, commission: commission, isActive: active, createdDate: billDate));

Future<int> _bill(int customer, List<(double, int?)> lines) {
  final bill = BillDraft();
  for (final (price, staff) in lines) {
    bill.lines.add(BillLine(service: billService(price), price: price)..staffId = staff);
  }
  return VisitDao().insertVisit(
      bill.toVisit(customerId: customer, visitDate: billDate, createdDate: billDate),
      [for (final l in bill.lines) l.toVisitService(billDate)], const []);
}

Future<void> _update(int id, void Function(BillDraft bill) change) async {
  final bill = BillDraft.edit((await VisitDao().get(id))!);
  change(bill);
  await VisitDao().updateVisit(
      bill.toVisit(
          customerId: bill.editing!.customerId, visitDate: billDate, createdDate: billDate),
      [for (final l in bill.lines) l.toVisitService(billDate)]);
}

Future<List<(Object?, Object?, Object?, Object?)>> _report() async => [
      for (final r in await ReportDao().getStaffSales('2026-01-01', '2026-02-01'))
        (r['name'], r['quantity'], r['revenue'], r['commission']),
    ];

Appointment _appointment(int customer, List<int?> staff, {String start = '10:00'}) => Appointment(
      customerId: customer,
      serviceNameSnapshot: 'Cut',
      appointmentDate: '2026-01-15',
      startTime: start,
      endTime: '11:00',
      createdDate: billDate,
      services: [
        for (final id in staff)
          AppointmentService(
              appointmentId: 0,
              categoryNameSnapshot: 'Hair',
              serviceNameSnapshot: 'Cut',
              price: 200,
              total: 200,
              staffId: id),
      ],
    );

void main() {
  useTestDatabase();

  test('each person has their services, sales and commission', () async {
    final customer = await addBillCustomer();
    final meena = await _add('Meena', commission: 10);
    final rita = await _add('Rita');
    await _bill(customer, [(500, meena), (300, rita), (200, null)]);
    await _bill(customer, [(1000, meena)]);
    final cancelled = await _bill(customer, [(700, rita)]);
    await VisitDao().cancelVisit(cancelled, 'Mistake');
    expect(await _report(), [
      ('Meena', 2, 1500, 150),
      ('Rita', 1, 300, 0),
      (null, 1, 200, 0),
    ]);
  });

  test('a bill keeps the commission it was saved with, unless the person changes', () async {
    final customer = await addBillCustomer();
    final meena = await _add('Meena', commission: 10);
    final rita = await _add('Rita', commission: 5);
    final id = await _bill(customer, [(500, meena), (100, null)]);
    await _add('Meena Rao', id: meena, commission: 20);
    await _update(id, (bill) => bill.lines.last.staffId = meena);
    // The first service was agreed at 10%, the one added now at 20%.
    expect(await _report(), [('Meena Rao', 2, 600, 70)]);
    await _update(id, (bill) => bill.lines.first.staffId = rita);
    expect(await _report(), [('Rita', 1, 500, 25), ('Meena Rao', 1, 100, 20)]);
    expect((await VisitDao().get(id))!.services.first.staffName, 'Rita');
  });

  test('someone on a bill cannot be deleted, and names are unique', () async {
    final meena = await _add('Meena');
    final wrong = await _add('Wrong');
    await _bill(await addBillCustomer(), [(500, meena)]);
    await expectLater(_dao.delete(meena), throwsA(isA<InUseException>()));
    await _dao.delete(wrong);
    await expectLater(_add('meena'), throwsA(isA<DuplicateException>()));
    expect((await _dao.getAll()).single.name, 'Meena');
  });

  test('different people can work at the same time', () async {
    final customer = await addBillCustomer();
    final meena = await _add('Meena');
    final rita = await _add('Rita');
    final booked = _appointment(customer, [meena]);
    await AppointmentDao().insert(booked, services: booked.services);
    Future<int> overlaps(List<int?> staff) async =>
        (await AppointmentDao().getOverlapping([_appointment(customer, staff, start: '10:30')]))
            .length;
    expect(await overlaps([rita]), 0);
    expect(await overlaps([meena]), 1);
    expect(await overlaps([rita, meena]), 1);
    expect(await overlaps([null]), 1);
    expect(await overlaps([rita, null]), 1);
  });

  test('the bill of an appointment starts with its staff', () async {
    final customer = await addBillCustomer();
    final meena = await _add('Meena', commission: 10);
    final booked = _appointment(customer, [meena, null]);
    final id = await AppointmentDao().insert(booked, services: booked.services);
    final saved = (await AppointmentDao().get(id))!;
    expect(saved.services.first.label, 'Cut (Meena)');
    final bill =
        BillDraft.fromAppointment(saved, await AppointmentProvider().buildPrefillServices(saved));
    expect([for (final l in bill.lines) l.staffId], [meena, null]);
    expect(BillDraft.fromJson(bill.toJson()).lines.first.staffId, meena);
  });

  test('staff are in a backup, and version 25 gets them', () async {
    final meena = await _add('Meena', commission: 10);
    final id = await _bill(await addBillCustomer(), [(500, meena)]);
    await BackupService().importData(await BackupService().exportAllData());
    expect((await VisitDao().get(id))!.services.single.staffName, 'Meena');

    var db = await AppDatabase.instance.database;
    await db.execute('PRAGMA foreign_keys = OFF');
    await db.execute('ALTER TABLE visit_services DROP COLUMN staff_id');
    await db.execute('ALTER TABLE visit_services DROP COLUMN commission');
    await db.execute('ALTER TABLE appointment_services DROP COLUMN staff_id');
    await db.execute('DROP TABLE staff');
    await db.execute('PRAGMA user_version = 25');
    await AppDatabase.instance.close();
    db = await AppDatabase.instance.database;
    expect(await _report(), [(null, 1, 500, 0)]);
    await _bill(1, [(100, await _add('Rita'))]);
    expect((await _report()).first, ('Rita', 1, 100, 0));
  });

  testWidgets('choosing who did each service on a bill', (tester) async {
    await tester.runAsync(() async {
      await _add('Meena');
      await _add('Rita');
      await _add('Gone', active: false);
    });
    await openNewVisit(tester);
    await tester.tap(find.text('Asha'));
    await settleApp(tester);
    await chooseService(tester, 'Cut');
    await tester.tap(find.text('Facial'));
    await tester.pumpAndSettle();
    await continueToPayment(tester);
    expect(find.text('Who does the work'), findsOneWidget);
    await tester.tap(find.text('Staff'));
    await tester.pumpAndSettle();
    expect(find.text('Gone'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Meena').first); // all services
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Rita').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Meena, Rita'), findsOneWidget);
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    await tester.runAsync(() async {
      final visit = (await VisitDao().get(1))!;
      expect([for (final VisitService s in visit.services) s.staffName], ['Meena', 'Rita']);
    });
  });

  testWidgets('without staff nothing asks for them', (tester) async {
    await openNewVisit(tester);
    await tester.tap(find.text('Asha'));
    await settleApp(tester);
    await chooseService(tester, 'Cut');
    await continueToPayment(tester);
    expect(find.text('Staff'), findsNothing);
  });
}
