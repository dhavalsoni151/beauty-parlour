import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

const _from = '2026-01-01T00:00:00.000';
const _to = '2026-02-01T00:00:00.000';

Future<void> _writeOff(int id, double amount) => VisitProvider().writeOffVisit(
    id,
    WriteOff(visitId: id, amount: amount, writeOffDate: billDate, reason: 'Moved away'),
    0);

/// Edits the bill to a new total, as the billing screen would.
Future<void> _editTotal(int id, double total) async {
  final v = (await VisitDao().get(id))!;
  await VisitDao().updateVisit(
    Visit.fromMap({...v.toMap(), 'subtotal': total, 'final_total': total}),
    [billLine(total)],
  );
}

Matcher _refused(String message) => throwsA(
    isA<BillException>().having((e) => e.message, 'message', contains(message)));

Future<void> _expectBill(int id,
    {required double total,
    required double paid,
    required double pending,
    required PaymentStatus status}) async {
  final v = (await VisitDao().get(id))!;
  expect([v.finalTotal, v.totalPaid, v.pendingAmount, v.paymentStatus],
      [total, paid, pending, status]);
  expect(v.services.single.total, total);
}

/// Pending and written-off totals from both reports that show them.
Future<void> _expectReports({required double pending, required double writtenOff}) async {
  final stats = await ReportDao().getDashboardStats(_from, _to);
  expect(stats['pending'], pending);
  expect(stats['written_off'], writtenOff);
  final customer = (await ReportDao().getTopCustomers(_from, _to)).single;
  expect(customer['pending'], pending);
  expect(customer['written_off'], writtenOff);
}

void main() {
  useTestDatabase();

  group('reversing a write-off', () {
    test('restores the balance, keeps the record and updates reports', () async {
      final id = await addBill(paid: 400);
      await _writeOff(id, 600);
      await _expectReports(pending: 0, writtenOff: 600);

      await VisitProvider().reverseWriteOff(id);

      await _expectBill(id,
          total: 1000, paid: 400, pending: 600, status: PaymentStatus.partiallyPaid);
      await _expectReports(pending: 600, writtenOff: 0);
      final record = (await WriteOffDao().getForVisit(id)).single;
      expect(record.amount, 600);
      expect(record.reason, 'Moved away');
      expect(record.reversedDate, isNotNull);
    });

    test('an unpaid bill becomes pending again', () async {
      final id = await addBill();
      await _writeOff(id, 1000);
      await VisitProvider().reverseWriteOff(id);
      await _expectBill(id,
          total: 1000, paid: 0, pending: 1000, status: PaymentStatus.pending);
    });

    test('writing off again counts only the new write-off', () async {
      final id = await addBill(paid: 400);
      await _writeOff(id, 600);
      await VisitProvider().reverseWriteOff(id);
      await _writeOff(id, 600);
      await _expectReports(pending: 0, writtenOff: 600);
    });

    test('is refused when there is nothing to reverse', () async {
      final id = await addBill(paid: 400);
      await expectLater(VisitProvider().reverseWriteOff(id), _refused('no write-off'));
      await _expectBill(id,
          total: 1000, paid: 400, pending: 600, status: PaymentStatus.partiallyPaid);
    });

    test('repairs a bill left both pending and written off by an older version', () async {
      final id = await addBill(paid: 400);
      await _writeOff(id, 600);
      await VisitDao().updateVisitPayment(id, 400, 600, 'PARTIALLY_PAID');
      await _expectReports(pending: 600, writtenOff: 600);

      await expectLater(_editTotal(id, 1200), _refused('written off'));
      await VisitProvider().reverseWriteOff(id);
      await _expectReports(pending: 600, writtenOff: 0);
    });

    test('changes nothing if the second step fails', () async {
      final id = await addBill(paid: 400);
      await _writeOff(id, 600);
      final db = await AppDatabase.instance.database;
      await db.execute('CREATE TRIGGER fail BEFORE UPDATE ON visits '
          "BEGIN SELECT RAISE(ABORT, 'disk error'); END");

      await expectLater(VisitProvider().reverseWriteOff(id), throwsA(anything));

      expect((await WriteOffDao().getForVisit(id)).single.reversedDate, isNull);
    });

    test('survives a backup and restore', () async {
      final id = await addBill(paid: 400);
      await _writeOff(id, 600);
      await VisitProvider().reverseWriteOff(id);
      final file = jsonDecode(jsonEncode(await BackupService().exportAllData()))
          as Map<String, dynamic>;
      await BackupService().importData(file);
      expect((await WriteOffDao().getForVisit(id)).single.reversedDate, isNotNull);
      await _expectReports(pending: 600, writtenOff: 0);
    });

    test('a version 7 backup restores with its write-offs still applying', () async {
      final id = await addBill(paid: 400);
      await _writeOff(id, 600);
      final file = jsonDecode(jsonEncode(await BackupService().exportAllData()))
          as Map<String, dynamic>;
      file['schemaVersion'] = file['version'] = 7;
      (file['write_offs'] as List).single.remove('reversed_date');
      await BackupService().importData(file);
      await _expectReports(pending: 0, writtenOff: 600);
    });
  });

  group('editing a bill', () {
    test('is refused while the balance is written off, then allowed', () async {
      final id = await addBill(paid: 400);
      await _writeOff(id, 600);
      await expectLater(_editTotal(id, 1200), _refused('Reverse the write-off'));
      await _expectBill(id,
          total: 1000, paid: 400, pending: 0, status: PaymentStatus.writtenOff);

      await VisitProvider().reverseWriteOff(id);
      await _editTotal(id, 1200);
      await _expectBill(id,
          total: 1200, paid: 400, pending: 800, status: PaymentStatus.partiallyPaid);
    });

    test('cannot go below the amount paid', () async {
      final id = await addBill(paid: 400);
      await expectLater(_editTotal(id, 399), _refused('₹400 has already been paid'));
      await _expectBill(id,
          total: 1000, paid: 400, pending: 600, status: PaymentStatus.partiallyPaid);
    });

    test('can go down to exactly the amount paid', () async {
      final id = await addBill(paid: 400);
      await _editTotal(id, 400);
      await _expectBill(id,
          total: 400, paid: 400, pending: 0, status: PaymentStatus.paid);
    });

    test('uses the recorded payments if an older version lowered the paid total', () async {
      final id = await addBill(paid: 400);
      await VisitDao().updateVisitPayment(id, 300, 0, 'PAID');
      await expectLater(_editTotal(id, 300), _refused('₹400'));
      await _editTotal(id, 500);
      await _expectBill(id,
          total: 500, paid: 400, pending: 100, status: PaymentStatus.partiallyPaid);
    });
  });

  test('upgrading from version 7 keeps write-offs and matches a new install', () async {
    Future<Set<Object?>> columns() async => (await (await AppDatabase.instance.database)
            .rawQuery('PRAGMA table_info(write_offs)'))
        .map((c) => c['name'])
        .toSet();

    final id = await addBill(paid: 400);
    await _writeOff(id, 600);
    final newInstall = await columns();
    final db = await AppDatabase.instance.database;
    await db.execute('ALTER TABLE write_offs DROP COLUMN reversed_date');
    await db.execute('PRAGMA user_version = 7');
    await AppDatabase.instance.close();

    expect(await columns(), newInstall);
    final version = await (await AppDatabase.instance.database).rawQuery('PRAGMA user_version');
    expect(version.single['user_version'], AppDatabase.schemaVersion);
    await _expectReports(pending: 0, writtenOff: 600);
    await VisitProvider().reverseWriteOff(id);
    await _expectReports(pending: 600, writtenOff: 0);
  });
}
