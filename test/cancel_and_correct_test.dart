import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:beauty_parlour/core/services/notification_service.dart';
import 'package:beauty_parlour/features/visits/visit_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

const _from = '2026-01-01T00:00:00.000';
const _to = '2026-02-01T00:00:00.000';

class _Notifications extends Fake implements NotificationService {
  final scheduled = <int?>[];

  @override
  Future<void> cancelReminder(int appointmentId) async {}

  @override
  Future<void> scheduleAppointmentReminder(Appointment appointment) async =>
      scheduled.add(appointment.id);
}

Matcher _refused(String message) =>
    throwsA(isA<BillException>().having((e) => e.message, 'message', contains(message)));

Future<Visit> _bill(int id) async => (await VisitDao().get(id))!;

Future<void> _expectBill(int id, double paid, double pending, PaymentStatus status) async {
  final v = await _bill(id);
  expect((v.totalPaid, v.pendingAmount, v.paymentStatus), (paid, pending, status));
}

/// Everything the app reports about visits, as text that can be compared.
Future<Map<String, String>> _reports(int customerId) async {
  final reports = ReportDao();
  final packages = PackageDao();
  final results = <String, Object?>{
    'summary': await reports.getDashboardStats(_from, _to),
    'trend': await reports.getDailySalesTrend(_from, _to),
    'methods': await reports.getPaymentMethodBreakdown(_from, _to),
    'categories': await reports.getTopCategories(_from, _to),
    'types': await reports.getTopServiceTypes(_from, _to, categoryName: 'Hair'),
    'services': await reports.getTopServices(_from, _to),
    'customers': await reports.getTopCustomers(_from, _to),
    'customer': await reports.getCustomerStats(customerId),
    // Counts a customer as returning because of a January visit.
    'returning': (await reports.getDashboardStats(_to, '2026-03-01T00:00:00.000'))['returning_customers'],
    'package sales': await packages.getPackageSalesReport(startDate: _from, endDate: _to),
    'package usage': await packages.getPackageUsageReport(),
    'package discounts': await packages.getPackageDiscountSummary(startDate: _from, endDate: _to),
    'package dashboard': await packages.getDashboardStats(_from, _to),
    'reminders': [
      for (final c in await ReminderDao().findCandidates(minDaysSinceVisit: 0, minAmount: 0))
        '${c.customer.id} ${c.lastVisitId}'
    ],
    'reminder counts': '${await ReminderDao().getDueCounts([0])}',
    'pending': [for (final v in await VisitDao().getPendingVisits()) v.id],
  };
  return results.map((k, v) => MapEntry(k, jsonEncode(v)));
}

void main() {
  useTestDatabase();

  group('cancelling a visit', () {
    test('leaves every report as if the visit never happened', () async {
      final id = await addBill(paid: 400);
      await WriteOffDao().writeOff(id, 'Moved away');
      final db = await AppDatabase.instance.database;
      final customerId = (await _bill(id)).customerId;
      await db.update('visits', {
        'package_id': 1, 'package_name_snapshot': 'Bridal', 'package_normal_total': 1200,
        'package_price': 1000, 'package_discount': 200,
      });
      // A later visit, so the customer counts as returning because of January.
      final later = await VisitDao().insertVisit(
          Visit(
            customerId: customerId, visitDate: '2026-02-10T10:00:00.000', subtotal: 50,
            discountType: DiscountType.fixed, discountValue: 0, discountAmount: 0,
            finalTotal: 50, totalPaid: 0, pendingAmount: 50,
            paymentStatus: PaymentStatus.pending, createdDate: billDate,
          ),
          [billLine(50)],
          []);
      final before = await _reports(customerId);

      await VisitDao().cancelVisit(id, 'Wrong customer');
      final cancelled = await _reports(customerId);

      for (final table in ['payments', 'write_offs', 'visit_services']) {
        await db.delete(table, where: 'visit_id = ?', whereArgs: [id]);
      }
      await db.delete('visits', where: 'id = ?', whereArgs: [id]);
      expect(cancelled, await _reports(customerId));

      // Reports that a January visit changes must have changed.
      const unaffected = {'reminders', 'reminder counts', 'pending'};
      for (final name in before.keys.where((k) => !unaffected.contains(k))) {
        expect(cancelled[name], isNot(before[name]), reason: name);
      }

      // The other visit is now the only one; cancelling it empties the rest.
      await VisitDao().cancelVisit(later, 'Test');
      final empty = await _reports(customerId);
      expect((empty['reminders'], empty['pending']), ('[]', '[]'));
      expect(empty['reminder counts'], contains('0: 0'));
      final never = await ReminderDao()
          .findCandidates(minDaysSinceVisit: 0, includeNeverVisited: true);
      expect(never, hasLength(1));
    });

    test('leaves the customer\'s other visits as they were', () async {
      final kept = await addBill();
      final customerId = (await _bill(kept)).customerId;
      final db = await AppDatabase.instance.database;
      Future<int> another(String date) async {
        final id = await addBill();
        await db.update('visits', {'customer_id': customerId, 'visit_date': date},
            where: 'id = ?', whereArgs: [id]);
        return id;
      }

      // Written off, and marked as paid more than its recorded payments.
      final january = await another(billDate);
      await WriteOffDao().writeOff(january, 'x');
      await setStoredBalance(january, 300, 0, 'WRITTEN_OFF');
      await VisitDao().cancelVisit(january, 'x');
      expect((await ReportDao().getTopCustomers(_from, _to)).single['written_off'], 0);
      expect((await ReportDao().getDashboardStats(_from, _to))['collected'], 0);

      final february = await another('2026-02-10T10:00:00.000');
      const march = '2026-03-01T00:00:00.000';
      expect((await ReportDao().getDashboardStats(_to, march))['returning_customers'], 1);
      await VisitDao().cancelVisit(february, 'x');
      expect((await ReportDao().getDashboardStats(_to, march))['returning_customers'], 0);

      final aMonthAgo = (await db.rawQuery("SELECT date('now', 'localtime', '-1 month') AS d"))
          .single['d'] as String;
      final monthAgo = await another(aMonthAgo);
      expect(await ReminderDao().findMonthlyAnniversaryCandidates(), hasLength(1));
      await VisitDao().cancelVisit(monthAgo, 'x');
      expect(await ReminderDao().findMonthlyAnniversaryCandidates(), isEmpty);
    });

    test('keeps the record, and nothing on it can be changed', () async {
      final id = await addBill(paid: 400);
      await VisitDao().cancelVisit(id, 'Entered twice');

      final v = await _bill(id);
      expect((v.totalPaid, v.pendingAmount, v.isCancelled), (400, 0, true));
      expect(v.cancelReason, 'Entered twice');
      expect(v.cancelledDate, isNotNull);
      expect(v.payments.single.amount, 400);
      expect(v.services, hasLength(1));

      final refused = _refused('was cancelled');
      await expectLater(VisitDao().cancelVisit(id, 'x'), refused);
      await expectLater(VisitDao().updateVisit(v, [billLine(5)]), refused);
      await expectLater(PaymentDao().receive(id, 10, PaymentMethod.cash), refused);
      await expectLater(WriteOffDao().writeOff(id, 'x'), refused);
      await expectLater(WriteOffDao().reverseForVisit(id), refused);
      await expectLater(PaymentDao().cancel(v.payments.single.id!, 'x'), refused);
    });

    test('makes its appointment pending again', () async {
      final db = await AppDatabase.instance.database;
      final id = await addBill();
      await db.insert('appointments', {
        'id': 7, 'customer_id': (await _bill(id)).customerId, 'visit_id': id,
        'appointment_date': '2026-01-15', 'start_time': '10:00', 'status': 'COMPLETED',
        'created_date': billDate,
      });
      expect(await VisitDao().cancelVisit(id, 'Wrong bill'), 7);
      final appointment = (await AppointmentDao().get(7))!;
      expect((appointment.status, appointment.visitId), (AppointmentStatus.pending, null));

      final notifications = _Notifications();
      await AppointmentProvider(notifications: notifications).onReopened(7);
      expect(notifications.scheduled, [7]);
    });

    test('changes nothing if a step fails', () async {
      final id = await addBill(paid: 400);
      await failOn('UPDATE OF cancelled_date ON visits');
      await expectLater(VisitDao().cancelVisit(id, 'x'), throwsA(anything));
      await _expectBill(id, 400, 600, PaymentStatus.partiallyPaid);
    });

    test('survives a backup and restore', () async {
      final id = await addBill(paid: 400);
      await VisitDao().cancelVisit(id, 'Entered twice');
      final file = jsonDecode(jsonEncode(await BackupService().exportAllData()))
          as Map<String, dynamic>;
      await BackupService().importData(file);
      expect((await _bill(id)).cancelReason, 'Entered twice');
    });
  });

  group('payments', () {
    Future<Payment> only(int id) async => (await _bill(id)).payments.single;

    test('a cancelled payment is owed again and is not collected', () async {
      final id = await addBill(paid: 400);
      await PaymentDao().cancel((await only(id)).id!, 'Bounced');
      await _expectBill(id, 0, 1000, PaymentStatus.pending);
      final record = await only(id);
      expect((record.amount, record.cancelReason, record.isCancelled), (400, 'Bounced', true));
      expect((await ReportDao().getDashboardStats(_from, _to))['collected'], 0);
      expect(await ReportDao().getPaymentMethodBreakdown(_from, _to), isEmpty);

      await expectLater(PaymentDao().cancel(record.id!, 'x'), _refused('already cancelled'));
      await PaymentDao().receive(id, 1000, PaymentMethod.upi);
      await _expectBill(id, 1000, 0, PaymentStatus.paid);
    });

    test('a corrected payment keeps its date and the old record', () async {
      final id = await addBill(paid: 400);
      await PaymentDao().correct((await only(id)).id!, 'Was UPI', 600, PaymentMethod.upi);
      await _expectBill(id, 600, 400, PaymentStatus.partiallyPaid);
      final payments = (await _bill(id)).payments;
      expect(payments.map((p) => (p.amount, p.isCancelled, p.paymentDate)),
          unorderedEquals([(400, true, billDate), (600, false, billDate)]));
      expect(await ReportDao().getPaymentMethodBreakdown(_from, _to),
          [{'payment_method': 'UPI', 'total': 600}]);
    });

    test('a correction cannot overpay the bill, and changes nothing if refused', () async {
      final id = await addBill(paid: 400);
      await PaymentDao().receive(id, 100, PaymentMethod.cash);
      final first = (await _bill(id)).payments.first;
      for (final amount in [901.0, 0.0, double.nan]) {
        await expectLater(
            PaymentDao().correct(first.id!, 'x', amount, PaymentMethod.cash), throwsA(isA<BillException>()));
      }
      await _expectBill(id, 500, 500, PaymentStatus.partiallyPaid);
      expect((await _bill(id)).payments.where((p) => p.isCancelled), isEmpty);
      await PaymentDao().correct(first.id!, 'x', 900, PaymentMethod.cash);
      await _expectBill(id, 1000, 0, PaymentStatus.paid);
    });

    test('are locked while the balance is written off', () async {
      final id = await addBill(paid: 400);
      await WriteOffDao().writeOff(id, 'Moved away');
      await expectLater(PaymentDao().cancel((await only(id)).id!, 'x'), _refused('Reverse the write-off'));
    });
  });

  group('on the bill screen', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 25; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<int> open(WidgetTester tester, Future<int> Function() create) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final id = (await tester.runAsync(create))!;
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => VisitProvider()),
          ChangeNotifierProvider(
              create: (_) => AppointmentProvider(notifications: _Notifications())),
        ],
        child: MaterialApp(home: VisitDetailScreen(visitId: id)),
      ));
      await settle(tester);
      return id;
    }

    testWidgets('a bill is cancelled with a reason', (tester) async {
      final id = await open(tester, () => addBill(paid: 400));
      await tester.tap(find.text('Cancel This Bill'));
      await tester.pumpAndSettle();
      expect(find.textContaining('₹400 recorded as paid'), findsOneWidget);

      await tester.tap(find.text('Cancel Bill'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a reason'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Entered twice');
      await tester.tap(find.text('Cancel Bill'));
      await settle(tester);
      expect(find.text('Entered twice'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
      for (final gone in ['Cancel This Bill', 'Receive Payment', 'Write Off', 'Receive']) {
        expect(find.text(gone), findsNothing);
      }
      expect(find.byTooltip('Edit bill'), findsNothing);
      expect(find.byTooltip('Change payment'), findsNothing);
      expect((await tester.runAsync(() => _bill(id)))!.isCancelled, isTrue);
    });

    testWidgets('a payment is corrected, then cancelled', (tester) async {
      final id = await open(tester, () => addBill(paid: 400));
      await tester.tap(find.byTooltip('Change payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Correct payment'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '500');
      await tester.enterText(find.byType(TextFormField).last, 'Typed wrong');
      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(find.text('Cancelled: Typed wrong'), findsOneWidget);
      await tester.runAsync(() => _expectBill(id, 500, 500, PaymentStatus.partiallyPaid));

      await tester.tap(find.byTooltip('Change payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel payment'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Bounced');
      await tester.tap(find.text('Cancel Payment'));
      await settle(tester);
      expect(find.text('Cancelled: Bounced'), findsOneWidget);
      await tester.runAsync(() => _expectBill(id, 0, 1000, PaymentStatus.pending));
    });

    testWidgets('write-offs show their amount, date and reason', (tester) async {
      await open(tester, () async {
        final id = await addBill(paid: 400);
        await WriteOffDao().writeOff(id, 'Moved away');
        await WriteOffDao().reverseForVisit(id);
        await WriteOffDao().writeOff(id, 'Still away');
        return id;
      });
      expect(find.text('Moved away'), findsOneWidget);
      expect(find.text('Still away'), findsOneWidget);
      expect(find.text('Amount (reversed)'), findsOneWidget);
      expect(find.text('Reversed'), findsOneWidget);
    });
  });
}
