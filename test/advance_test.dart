import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

final _dao = PrepaidDao();
final _today = isoDate(DateTime.now());

Future<int> _book(int customerId) => AppointmentDao().insert(Appointment(
    customerId: customerId,
    serviceNameSnapshot: 'Cut',
    appointmentDate: _today,
    startTime: '10:00',
    createdDate: billDate));

Future<double> _left(int appointmentId) async => (await AppointmentDao().get(appointmentId))!.advance;
Future<double> _credit(int customerId) async => (await _dao.getCredit(customerId))?.balance ?? 0;

Future<double> _collected() async {
  final range = DateRange.today();
  return (await ReportDao().getDashboardStats(
      range.start.toIso8601String(), range.endExclusive.toIso8601String()))['collected'] as double;
}

/// Makes the bill of [appointmentId], with [used] of its advance.
Future<int> _bill(int customerId, int appointmentId, double total, double used) async {
  final advance = (await _dao.getAdvance(appointmentId))!;
  return VisitDao().insertVisit(
    Visit(
      customerId: customerId,
      visitDate: DateTime.now().toIso8601String(),
      subtotal: total,
      discountType: DiscountType.fixed,
      discountValue: 0,
      discountAmount: 0,
      finalTotal: total,
      totalPaid: used,
      pendingAmount: total - used,
      paymentStatus: PaymentStatusX.fromAmounts(used, total - used),
      createdDate: billDate,
    ),
    [billLine(total)],
    [
      if (used > 0)
        Payment(
            visitId: 0,
            paymentDate: DateTime.now().toIso8601String(),
            amount: used,
            paymentMethod: PaymentMethod.prepaid,
            prepaidId: advance.id),
    ],
    appointmentId: appointmentId,
  );
}

Matcher _refuses(String why) =>
    throwsA(isA<UserMessageException>().having((e) => e.message, 'message', contains(why)));

void main() {
  useTestDatabase();

  test('an advance pays its bill, and the rest becomes credit', () async {
    final asha = await addBillCustomer();
    final booked = await _book(asha);
    await _dao.addAdvance(booked, 300, PaymentMethod.upi);
    await _dao.addAdvance(booked, 200, PaymentMethod.cash, note: 'Second part');
    expect(await _left(booked), 500);
    expect((await AppointmentDao().getAll()).single.advance, 500);
    expect((await _dao.getUsable(asha)), isEmpty, reason: 'only for its own appointment');
    expect((await _dao.getUsable(asha, appointmentId: booked)).single.balance, 500);

    final bill = await _bill(asha, booked, 350, 350);
    expect(await _left(booked), 0);
    expect(await _credit(asha), 150);
    expect(await _collected(), 500, reason: 'never counted twice');

    // Cancelling the bill puts everything back as it was.
    await VisitDao().cancelVisit(bill, 'Mistake');
    expect(await _left(booked), 500);
    expect(await _credit(asha), 0);
    expect(await _collected(), 500);
  });

  test('the bill of an appointment can\'t be cancelled once the rest was used', () async {
    final asha = await addBillCustomer();
    final booked = await _book(asha);
    await _dao.addAdvance(booked, 500, PaymentMethod.cash);
    final bill = await _bill(asha, booked, 350, 350);
    final other = await addBill(customerId: asha, total: 150);
    await PaymentDao().receive(other, 150, PaymentMethod.cash,
        prepaidId: (await _dao.getCredit(asha))!.id);
    await expectLater(VisitDao().cancelVisit(bill, 'x'), _refuses('used since'));
    expect((await AppointmentDao().get(booked))!.status, AppointmentStatus.completed);
  });

  test('an advance of an appointment that won\'t happen is settled in three ways', () async {
    final asha = await addBillCustomer();
    final ids = [for (var i = 0; i < 3; i++) await _book(asha)];
    for (final id in ids) {
      await _dao.addAdvance(id, 100, PaymentMethod.cash);
    }
    await AppointmentDao().cancelAll(ids);
    expect((await _dao.getOpenAdvances(asha)), hasLength(3));
    final advances = [for (final id in ids) (await _dao.getAdvance(id))!.id!];
    await _dao.moveToCredit(advances[0], 'Cancelled');
    expect((await _credit(asha), await _collected()), (100, 300));
    await _dao.refund(advances[1], 100, PaymentMethod.cash, 'Cancelled');
    expect((await _credit(asha), await _collected()), (100, 200));
    await _dao.keep(advances[2], 'Did not come');
    expect((await _credit(asha), await _collected()), (100, 200));
    expect((await _dao.getOpenAdvances(asha)), isEmpty);
    for (final id in advances) {
      await expectLater(_dao.moveToCredit(id, 'x'), _refuses('above ₹0'));
      await expectLater(_dao.keep(id, 'x'), _refuses('above ₹0'));
    }
    await expectLater(
        _dao.addAdvance(ids.first, 100, PaymentMethod.cash), _refuses('booked appointment'));
  });

  test('an appointment with an advance keeps its customer and its record', () async {
    final asha = await addBillCustomer();
    final bina = await addBillCustomer();
    final booked = await _book(asha);
    await _dao.addAdvance(booked, 100, PaymentMethod.cash);
    final appointment = (await AppointmentDao().get(booked))!;
    await expectLater(AppointmentDao().update(appointment.copyWith(customerId: bina)),
        _refuses('another customer'));
    await AppointmentDao().update(appointment.copyWith(startTime: '12:00'));
    await expectLater(AppointmentDao().delete(booked), _refuses('cannot be deleted'));
  });

  testWidgets('taking an advance, billing with it, and settling a cancelled one', (tester) async {
    late int booked;
    await tester.runAsync(() async {
      await addParlourData();
      booked = await AppointmentDao().insert(
          Appointment(
              customerId: 1,
              serviceNameSnapshot: 'Colour',
              appointmentDate: _today,
              startTime: '10:00',
              createdDate: billDate),
          services: const [
            AppointmentService(
                appointmentId: 0,
                serviceId: 2,
                categoryId: 1,
                categoryNameSnapshot: 'Hair',
                serviceNameSnapshot: 'Colour',
                price: 800,
                total: 800),
          ]);
      await _book(1);
      await _dao.addAdvance(2, 250, PaymentMethod.cash);
    });
    final settings = SettingsProvider();
    await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow'));
    await tester.runAsync(settings.loadSettings);
    await openWholeApp(tester, settings);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));

    router.go('/');
    router.push('/appointment/$booked').ignore();
    await settleApp(tester);
    await tester.tap(find.text('Take an Advance'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '300');
    await tester.tap(find.text('Take'));
    await settleApp(tester);
    expect(find.text('₹300 paid in advance'), findsOneWidget);
    await tester.tap(find.text('Start the Bill'));
    await settleApp(tester);
    await continueToPayment(tester);
    expect(find.text('Using ₹300 of ₹300'), findsOneWidget);
    expect(find.text('Full ₹500'), findsOneWidget);
    await tester.tap(find.text('Full ₹500'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Bill'));
    await settleApp(tester);
    final visit = await tester.runAsync(() async => (await VisitDao().getVisits()).single);
    expect((visit!.totalPaid, visit.pendingAmount), (800, 0));

    router.go('/');
    router.push('/appointment/2').ignore();
    await settleApp(tester);
    await tester.tap(find.byTooltip('More for this appointment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel Appointment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel Appointment').last);
    await settleApp(tester);
    expect(find.text('What happens to the ₹250 advance?'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20)); // decide later
    await settleApp(tester);
    expect(find.text('₹250 is still held for this appointment.'), findsOneWidget);
    await tester.tap(find.text('Settle'));
    await settleApp(tester);
    await tester.tap(find.text('Keep as Credit'));
    await settleApp(tester);
    expect(find.textContaining('still held'), findsNothing);
    expect(await tester.runAsync(() => _credit(1)), 250);
    expect(tester.takeException(), isNull);
  });
}
