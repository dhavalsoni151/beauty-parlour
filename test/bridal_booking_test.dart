import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/booking.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite/sqflite.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

final _dao = PrepaidDao();
final _today = isoDate(DateTime.now());

Future<int> _book({int customerId = 1}) => BookingDao()
    .save(Booking(customerId: customerId, name: 'Wedding', createdDate: billDate));

Future<Booking> _get(int id) async => (await BookingDao().get(id))!;

/// An event with a cut for [price].
Future<int> _event(int booking, double price, {String name = 'Haldi', int customerId = 1}) =>
    AppointmentDao().insert(
        Appointment(
            customerId: customerId,
            serviceNameSnapshot: 'Cut',
            appointmentDate: _today,
            startTime: '10:00',
            bookingId: booking,
            eventName: name,
            createdDate: billDate),
        services: [
          AppointmentService(
              appointmentId: 0,
              serviceId: 1,
              categoryNameSnapshot: 'Hair',
              serviceNameSnapshot: 'Cut',
              price: price,
              total: price),
        ]);

/// The bill the app makes for an event.
Future<int> _billEvent(int event) async {
  final appointment = (await AppointmentDao().get(event))!;
  final bill = BillDraft.fromAppointment(
      appointment, await AppointmentProvider().buildPrefillServices(appointment))
    ..offer([
      ...await _dao.getOpenPackages(customerId: 1),
      ...await _dao.getUsable(1, appointmentId: event),
    ], useAdvance: true, useSessions: false);
  final now = DateTime.now().toIso8601String();
  return VisitDao().insertVisit(
    bill.toVisit(customerId: 1, visitDate: now, createdDate: now),
    [for (final l in bill.lines) l.toVisitService(now)],
    bill.toPayments(now),
    appointmentId: event,
  );
}

Future<Map<String, dynamic>> _report() {
  final range = DateRange.today();
  return ReportDao()
      .getDashboardStats(range.start.toIso8601String(), range.endExclusive.toIso8601String());
}

Matcher _refuses(String why) =>
    throwsA(isA<UserMessageException>().having((e) => e.message, 'message', contains(why)));

void main() {
  useTestDatabase();

  test('bills of the events use the payments, and nothing counts twice', () async {
    await addParlourData();
    final id = await _book();
    final haldi = await _event(id, 3000);
    final wedding = await _event(id, 7000, name: 'Wedding');
    await _dao.addBookingMoney(id, 4000, PaymentMethod.upi);
    await _dao.addBookingMoney(id, 1000, PaymentMethod.cash);
    var booking = await _get(id);
    expect((booking.agreed, booking.received, booking.stillToPay), (10000, 5000, 5000));

    final first = await _billEvent(haldi);
    expect((await VisitDao().get(first))!.paymentStatus, PaymentStatus.paid);
    booking = await _get(id);
    expect((booking.agreed, booking.received, booking.stillToPay), (10000, 5000, 5000));
    expect((booking.pending, booking.held), (1, 2000));

    final second = await _billEvent(wedding);
    expect((await VisitDao().get(second))!.pendingAmount, 5000);
    await PaymentDao().receive(second, 5000, PaymentMethod.cash);
    booking = await _get(id);
    expect((booking.agreed, booking.received, booking.stillToPay), (10000, 10000, 0));
    expect(booking.isOpen, isFalse);
    final report = await _report();
    expect((report['collected'], report['net_sales']), (10000, 10000));

    // Cancelling a bill opens its event again, with the money back.
    await VisitDao().cancelVisit(first, 'Mistake');
    booking = await _get(id);
    expect((booking.agreed, booking.received, booking.held), (10000, 10000, 3000));
    expect((await _report())['collected'], 10000);
  });

  test('a cancelled event no longer counts, and what is left is settled', () async {
    await addParlourData();
    final id = await _book();
    final event = await _event(id, 3000);
    await _dao.addBookingMoney(id, 2000, PaymentMethod.cash);
    await AppointmentDao().cancelAll([event]);
    var booking = await _get(id);
    expect((booking.agreed, booking.stillToPay, booking.held), (0, 0, 2000));
    expect(booking.isOpen, isTrue, reason: 'the money is not settled');
    final money = (await _dao.getBookingMoney(id))!;
    await _dao.refund(money.id!, 500, PaymentMethod.cash, 'Cancelled');
    await _dao.moveToCredit(money.id!, 'Cancelled');
    booking = await _get(id);
    expect((booking.received, booking.isOpen), (0, false));
    expect((await _dao.getCredit(1))!.balance, 1500);
    expect((await _report())['collected'], 1500);
  });

  test('money of a booking is only for its own events', () async {
    await addParlourData();
    final id = await _book();
    await _event(id, 3000);
    final other = await _event(await _book(), 500);
    await _dao.addBookingMoney(id, 2000, PaymentMethod.cash);
    expect(await _dao.getUsable(1), isEmpty);
    expect(await _dao.getUsable(1, appointmentId: other), isEmpty);
    await expectLater(_event(id, 100, customerId: 2), _refuses('customer of its booking'));
    final event = (await AppointmentDao().getAll(bookingId: id)).single;
    await expectLater(AppointmentDao().update(event.copyWith(customerId: 2)),
        _refuses('customer of its booking'));
    expect(event.copyWith(startTime: '12:00').bookingId, id);
    await expectLater(
        _dao.addBookingMoney(id, 0, PaymentMethod.cash), _refuses('above ₹0'));
  });

  test('a prepaid package leaves an agreed price alone', () async {
    await addParlourData();
    await _dao.sellPackage(
        customerId: 1, serviceId: 1, serviceName: 'Cut', sessions: 2, price: 300, paid: 300,
        expiryDate: '2099-01-01');
    final bill = await _billEvent(await _event(await _book(), 3000));
    expect((await VisitDao().get(bill))!.finalTotal, 3000);
  });

  test('only an empty booking is deleted, and backups keep bookings', () async {
    await addParlourData();
    final empty = await _book();
    final id = await _book(customerId: 2);
    await _event(id, 3000, customerId: 2);
    await _dao.addBookingMoney(id, 2000, PaymentMethod.cash);
    await expectLater(BookingDao().delete(id), _refuses('events or payments'));
    await BookingDao().delete(empty);
    final file = await BackupService().exportAllData();
    await BackupService().importData(file);
    final booking = (await BookingDao().getAll(customerId: 2)).single;
    expect((booking.name, booking.agreed, booking.held), ('Wedding', 3000, 2000));

    // A backup from before bookings.
    await BackupService().importData({...file, 'schemaVersion': 22}
      ..remove('bookings')
      ..['appointments'] = [
        for (final a in file['appointments'] as List)
          {...(a as Map<String, dynamic>)}
            ..remove('booking_id')
            ..remove('event_name'),
      ]
      ..['prepaid'] = []
      ..['prepaid_entries'] = []);
    expect(await BookingDao().getAll(), isEmpty);
    expect(await AppointmentDao().getAll(), hasLength(1));
  });

  test('an upgrade from the version before bookings', () async {
    Future<Set<String>> columns(Database db) async => {
          for (final table in ['bookings', 'appointments', 'prepaid'])
            for (final c in await db.rawQuery('PRAGMA table_info($table)')) '$table.${c['name']}',
        };
    await addParlourData();
    final credit = await addBillCustomer();
    await _dao.addCredit(credit, 100, PaymentMethod.cash);
    var db = await AppDatabase.instance.database;
    final fresh = await columns(db);
    await db.execute('PRAGMA foreign_keys = OFF');
    await db.execute('DROP INDEX idx_appointments_booking');
    await db.execute('ALTER TABLE appointments DROP COLUMN booking_id');
    await db.execute('ALTER TABLE appointments DROP COLUMN event_name');
    await db.execute('ALTER TABLE prepaid DROP COLUMN booking_id');
    await db.execute('DROP TABLE bookings');
    await db.execute('PRAGMA user_version = 22');
    await AppDatabase.instance.close();

    db = await AppDatabase.instance.database;
    expect(await columns(db), fresh);
    expect((await _dao.getCredit(credit))!.balance, 100);
    await _event(await _book(), 3000);
    expect((await BookingDao().getAll()).single.agreed, 3000);
  });

  testWidgets('a wedding from booking to bill', (tester) async {
    await tester.runAsync(addParlourData);
    final settings = SettingsProvider();
    await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow'));
    await tester.runAsync(settings.loadSettings);
    await openWholeApp(tester, settings);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));

    router.push('/bridal-booking/new?customerId=1').ignore();
    await settleApp(tester);
    await tester.tap(find.text('Save Booking'));
    await settleApp(tester);
    await tester.tap(find.text('Add Event'));
    await settleApp(tester);
    expect(find.text('New Event'), findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);
    await tester.tap(find.text('Add Service'));
    await tester.pumpAndSettle();
    await chooseService(tester, 'Cut');
    await tester.tap(find.text('Colour').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('₹1,000'), findsOneWidget, reason: 'the usual prices');
    await tester.enterText(find.widgetWithText(TextField, 'Agreed Price'), '5555');
    await tester.tap(find.text('Save Event'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter the name of the event.'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, 1500));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Haldi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Event'));
    await settleApp(tester);
    if (find.text('Not Now').evaluate().isNotEmpty) {
      await tester.tap(find.text('Not Now'));
      await settleApp(tester);
    }
    final event = (await tester.runAsync(AppointmentDao().getAll))!.single;
    expect(event.eventName, 'Haldi');
    expect([for (final s in event.services) s.price], [1111, 4444]);
    if (find.text('Cancel').evaluate().isNotEmpty) {
      await tester.tap(find.text('Cancel')); // the confirmation message
      await settleApp(tester);
    }

    router.go('/');
    router.push('/bridal-booking/1').ignore();
    await settleApp(tester);
    expect(find.text('Haldi'), findsOneWidget);
    await tester.tap(find.text('Receive Payment'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount *'), '2000');
    await tester.tap(find.text('Receive'));
    await settleApp(tester);
    expect(find.text('₹3,555'), findsWidgets, reason: 'still to pay');

    await tester.tap(find.text('Haldi'));
    await settleApp(tester);
    expect(find.text('Take an Advance'), findsNothing);
    await tester.tap(find.text('Start the Bill'));
    await settleApp(tester);
    await continueToPayment(tester);
    expect(find.text('Booking advance'), findsOneWidget);
    expect(find.text('Using ₹2,000 of ₹2,000'), findsOneWidget);
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    final visit = (await tester.runAsync(() async => (await VisitDao().getVisits()).single))!;
    expect((visit.finalTotal, visit.totalPaid), (5555, 2000));
    expect(tester.takeException(), isNull);
  });
}
