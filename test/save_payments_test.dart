import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/core/providers/category_provider.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/dashboard_provider.dart';
import 'package:beauty_parlour/core/providers/package_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:beauty_parlour/core/services/notification_service.dart';
import 'package:beauty_parlour/features/payments/pending_payments_screen.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

const _cash = PaymentMethod.cash;

Future<void> _expectBill(int id, double paid, double pending, PaymentStatus status,
    {required List<double> payments}) async {
  final v = (await VisitDao().get(id))!;
  expect([v.totalPaid, v.pendingAmount, v.paymentStatus], [paid, pending, status]);
  expect(v.payments.map((p) => p.amount), payments);
}

Future<int> _count(String table) async =>
    (await (await AppDatabase.instance.database).query(table)).length;

/// Books a one-service appointment for a new customer.
Future<int> _book({AppointmentStatus status = AppointmentStatus.pending}) async {
  final customerId = await CustomerDao()
      .insert(const Customer(name: 'Bina', createdDate: billDate));
  final categoryId =
      await CategoryDao().insert(Category(name: 'Hair', createdDate: billDate));
  final serviceId = await ServiceDao().insert(Service(
      categoryId: categoryId, name: 'Cut', defaultPrice: 500, createdDate: billDate));
  return AppointmentDao().insert(Appointment(
    customerId: customerId,
    serviceId: serviceId,
    categoryId: categoryId,
    serviceNameSnapshot: 'Cut',
    appointmentDate: '2026-01-15',
    startTime: '10:00',
    status: status,
    createdDate: billDate,
  ));
}

class _SilentNotifications extends Fake implements NotificationService {
  @override
  Future<void> cancelReminder(int appointmentId) async {}
}

void main() {
  useTestDatabase();

  group('receiving a payment', () {
    test('updates the balance and records the payment', () async {
      final id = await addBill(paid: 400);
      expect(await VisitProvider().receivePayment(id, 100, _cash), 100);
      await _expectBill(id, 500, 500, PaymentStatus.partiallyPaid, payments: [400, 100]);
      expect(await VisitProvider().receivePayment(id, 9999, PaymentMethod.upi), 500);
      await _expectBill(id, 1000, 0, PaymentStatus.paid, payments: [400, 100, 500]);
    });

    test('changes nothing if the balance cannot be updated', () async {
      final id = await addBill(paid: 400);
      await failOn('UPDATE ON visits');
      await expectLater(VisitProvider().receivePayment(id, 100, _cash), throwsA(anything));
      await _expectBill(id, 400, 600, PaymentStatus.partiallyPaid, payments: [400]);
    });

    test('adds nothing to a paid bill', () async {
      final id = await addBill(paid: 1000);
      expect(await VisitProvider().receivePayment(id, 100, _cash), 0);
      await _expectBill(id, 1000, 0, PaymentStatus.paid, payments: [1000]);
    });

    test('repairs a bill whose payment was saved without its balance', () async {
      final id = await addBill(paid: 1000);
      await setStoredBalance(id, 0, 1000, 'PENDING');
      expect(await VisitProvider().receivePayment(id, 1000, _cash), 0);
      await _expectBill(id, 1000, 0, PaymentStatus.paid, payments: [1000]);
    });

    test('is refused on a written-off bill or for a zero amount', () async {
      final id = await addBill(paid: 400);
      await expectLater(VisitProvider().receivePayment(id, 0, _cash),
          throwsA(isA<BillException>()));
      await VisitProvider().writeOffVisit(id, 'x');
      await expectLater(VisitProvider().receivePayment(id, 100, _cash),
          throwsA(isA<BillException>()));
      await _expectBill(id, 400, 0, PaymentStatus.writtenOff, payments: [400]);
    });
  });

  group('writing off', () {
    test('uses the stored balance', () async {
      final id = await addBill(paid: 400);
      await VisitProvider().writeOffVisit(id, 'Moved away');
      final record = (await WriteOffDao().getForVisit(id)).single;
      expect([record.amount, record.reason], [600, 'Moved away']);
      await _expectBill(id, 400, 0, PaymentStatus.writtenOff, payments: [400]);
    });

    test('changes nothing if the balance cannot be updated', () async {
      final id = await addBill(paid: 400);
      await failOn('UPDATE ON visits');
      await expectLater(VisitProvider().writeOffVisit(id, 'x'), throwsA(anything));
      expect(await _count('write_offs'), 0);
      await _expectBill(id, 400, 600, PaymentStatus.partiallyPaid, payments: [400]);
    });

    test('is refused twice, or when nothing is owed', () async {
      final id = await addBill(paid: 400);
      await VisitProvider().writeOffVisit(id, 'x');
      await expectLater(
          VisitProvider().writeOffVisit(id, 'x'), throwsA(isA<BillException>()));
      final paidBill = await addBill(paid: 1000);
      await expectLater(
          VisitProvider().writeOffVisit(paidBill, 'x'), throwsA(isA<BillException>()));
      expect(await _count('write_offs'), 1);
    });
  });

  group('saving a visit from an appointment', () {
    Future<int> save(int appointmentId) async {
      final appointment = (await AppointmentDao().get(appointmentId))!;
      return VisitProvider().saveVisit(
        Visit(
          customerId: appointment.customerId,
          visitDate: billDate,
          subtotal: 500,
          discountType: DiscountType.fixed,
          discountValue: 0,
          discountAmount: 0,
          finalTotal: 500,
          totalPaid: 500,
          pendingAmount: 0,
          paymentStatus: PaymentStatus.paid,
          createdDate: billDate,
        ),
        [billLine(500)],
        [const Payment(visitId: 0, paymentDate: billDate, amount: 500, paymentMethod: _cash)],
        appointmentId: appointmentId,
      );
    }

    Future<void> expectNothingSaved() async {
      expect([
        await _count('visits'),
        await _count('visit_services'),
        await _count('payments')
      ], [0, 0, 0]);
    }

    test('completes and links the appointment', () async {
      final appointmentId = await _book();
      final visitId = await save(appointmentId);
      final appointment = (await AppointmentDao().get(appointmentId))!;
      expect([appointment.status, appointment.visitId], [AppointmentStatus.completed, visitId]);
    });

    test('saves nothing if the appointment cannot be updated', () async {
      final appointmentId = await _book();
      await failOn('UPDATE ON appointments');
      await expectLater(save(appointmentId), throwsA(anything));
      await expectNothingSaved();
      expect((await AppointmentDao().get(appointmentId))!.status, AppointmentStatus.pending);
    });

    test('saves nothing if the appointment is no longer pending', () async {
      final appointmentId = await _book(status: AppointmentStatus.cancelled);
      await expectLater(save(appointmentId), throwsA(isA<BillException>()));
      await expectNothingSaved();
    });
  });

  Future<void> settle(WidgetTester tester, {Finder? until}) async {
    for (var i = 0; i < 300; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
      await tester.pump(const Duration(milliseconds: 50));
      if (i >= 20 && (until == null || until.evaluate().isNotEmpty)) return;
    }
  }

  Future<void> open(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => CustomerProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => ServiceProvider()),
        ChangeNotifierProvider(create: (_) => VisitProvider()),
        ChangeNotifierProvider(
            create: (_) => AppointmentProvider(notifications: _SilentNotifications())),
        ChangeNotifierProvider(create: (_) => PackageProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
      ],
      child: MaterialApp(home: screen),
    ));
    await settle(tester);
  }

  testWidgets('tapping Confirm twice records a part payment once', (tester) async {
    final id = (await tester.runAsync(() => addBill(paid: 400)))!;
    await open(tester, const PendingPaymentsScreen());
    await tester.tap(find.text('Receive'));
    await settle(tester);
    await tester.enterText(find.byType(TextFormField).first, '100');
    await tester.tap(find.text('Confirm'));
    await tester.tap(find.text('Confirm'));
    await settle(tester);

    expect(find.byType(PendingPaymentsScreen), findsOneWidget);
    expect(find.text('₹500'), findsWidgets);
    await tester.runAsync(() => _expectBill(id, 500, 500, PaymentStatus.partiallyPaid,
        payments: [400, 100]));
  });

  testWidgets('a write-off that fails shows a message and changes nothing', (tester) async {
    final id = (await tester.runAsync(() => addBill(paid: 400)))!;
    await open(tester, const PendingPaymentsScreen());
    await tester.runAsync(() => failOn('UPDATE ON visits'));
    await tester.tap(find.byTooltip('More for this bill'));
    await settle(tester, until: find.text('Write Off'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Write Off'));
    await settle(tester);
    await tester.tap(find.text('Write Off').last);
    await tester.pump();
    expect(find.text('Please enter a reason'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Moved away');
    await tester.tap(find.text('Write Off').last);
    await settle(tester, until: find.byType(SnackBar));
    expect(find.text('The write-off could not be saved. Please try again.'), findsOneWidget);
    await tester.runAsync(() => _expectBill(id, 400, 600, PaymentStatus.partiallyPaid,
        payments: [400]));
  });

  testWidgets('a failed refresh after saving does not look like a failed save', (tester) async {
    final appointmentId = (await tester.runAsync(_book))!;
    await open(tester, NewVisitScreen(fromAppointmentId: appointmentId));
    await tester.tap(find.text('Continue'));
    await settle(tester);
    // The dashboard reads expenses, so its refresh now fails after the save.
    await tester.runAsync(() async =>
        (await AppDatabase.instance.database).execute('DROP TABLE expenses'));
    await tester.tap(find.text('Save Bill'));
    await settle(tester, until: find.text('Visit Saved!'));

    expect(find.text('Visit Saved!'), findsOneWidget);
    expect(find.textContaining('Error saving visit'), findsNothing);
    await tester.runAsync(() async {
      expect(await _count('visits'), 1);
      expect((await AppointmentDao().get(appointmentId))!.status, AppointmentStatus.completed);
    });
  });
}
