import 'package:beauty_parlour/core/database/database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

const _january = ('2026-01-01T00:00:00.000', '2026-02-01T00:00:00.000');
const _february = ('2026-02-01T00:00:00.000', '2026-03-01T00:00:00.000');

Future<void> _pay(int visitId, String date, double amount, String method) async =>
    (await AppDatabase.instance.database).insert('payments', {
      'visit_id': visitId,
      'payment_date': date,
      'amount': amount,
      'payment_method': method,
    });

/// Collected and profit from the summary, and the total of each payment method.
Future<(Object?, Object?, Map<Object?, Object?>)> _money((String, String) month) async {
  final stats = await ReportDao().getDashboardStats(month.$1, month.$2);
  final methods = await ReportDao().getPaymentMethodBreakdown(month.$1, month.$2);
  return (
    stats['collected'],
    stats['profit'],
    {for (final m in methods) m['payment_method']: m['total']},
  );
}

void main() {
  useTestDatabase();

  test('money counts in the month it was paid, not the month of the visit', () async {
    final id = await addBill(total: 1000, paid: 400); // 15 January, cash
    await _pay(id, '2026-02-10T12:00:00.000', 500, 'UPI');
    await setStoredBalance(id, 900, 100, 'PARTIALLY_PAID');
    final db = await AppDatabase.instance.database;
    await db.insert('expense_categories', {'id': 1, 'name': 'Rent'});
    await db.insert('expenses', {
      'expense_category_id': 1, 'expense_date': '2026-02-05', 'description': 'Rent',
      'amount': 200, 'created_date': billDate,
    });

    final (january, januaryProfit, januaryMethods) = await _money(_january);
    expect((january, januaryProfit), (400, 400));
    expect(januaryMethods, {'CASH': 400});
    final (february, februaryProfit, februaryMethods) = await _money(_february);
    expect((february, februaryProfit), (500, 300));
    expect(februaryMethods, {'UPI': 500});

    // Sales stay with the visit.
    final (from, to) = _february;
    expect((await ReportDao().getDashboardStats(from, to))['net_sales'], 0);
  });

  test('the first and last moments of a month belong to it', () async {
    final id = await addBill();
    await _pay(id, '2026-02-01', 10, 'CASH');
    await _pay(id, '2026-02-01T00:00:00.000', 20, 'CASH');
    await _pay(id, '2026-02-28T23:59:59.999', 30, 'CASH');
    await _pay(id, '2026-03-01T00:00:00.000', 40, 'CASH');
    await _pay(id, '2026-01-31T23:59:59.999', 50, 'CASH');
    expect((await _money(_february)).$1, 60);
  });

  test('money paid on an imported bill without payment rows is not lost', () async {
    final id = await addBill(total: 1000, paid: 300);
    await setStoredBalance(id, 700, 300, 'PARTIALLY_PAID');
    final (collected, _, methods) = await _money(_january);
    expect(collected, 700);
    expect(methods, {'OTHER': 400, 'CASH': 300});
  });
}
