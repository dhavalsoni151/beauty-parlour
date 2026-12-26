import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/utils/bill_math.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectTotals(double subtotal, DiscountType type, double value,
      {double alreadyPaid = 0, required double discount, required double total}) {
    final t = billTotals(
        subtotal: subtotal, type: type, value: value, alreadyPaid: alreadyPaid);
    expect(t.total, closeTo(total, 1e-9));
    expect(t.discount, closeTo(discount, 1e-9));
  }

  const percent = DiscountType.percent;
  const fixed = DiscountType.fixed;

  test('discounts never exceed the bill', () {
    expectTotals(1000, percent, 100, discount: 1000, total: 0);
    expectTotals(1000, percent, 150, discount: 1000, total: 0);
    expectTotals(1000, fixed, 5000, discount: 1000, total: 0);
    expect(limitDiscountValue(percent, 150, 1000), 100);
    expect(limitDiscountValue(fixed, 5000, 1000), 1000);
  });

  test('invalid discounts count as none', () {
    for (final value in [0.0, -10.0, double.nan, double.infinity]) {
      expectTotals(1000, fixed, value, discount: 0, total: 1000);
      expectTotals(1000, percent, value, discount: 0, total: 1000);
    }
  });

  test('totals are whole rupees and match subtotal minus discount', () {
    expectTotals(333, percent, 10, discount: 33, total: 300);
    expectTotals(325, percent, 10, discount: 32, total: 293);
    expectTotals(999, percent, 12.5, discount: 125, total: 874);
    for (var subtotal = 1.0; subtotal < 500; subtotal++) {
      final t = billTotals(subtotal: subtotal, type: percent, value: 7.25);
      expect(t.total, t.total.roundToDouble());
      expect(subtotal - t.discount, t.total);
    }
  });

  test('package amounts that do not divide evenly round to the package price', () {
    expectTotals(333.33 * 3, fixed, 0, discount: 0, total: 1000);
  });

  test('editing an old bill paid with paise keeps it settled', () {
    expectTotals(299.70, fixed, 0, alreadyPaid: 299.70, discount: 0, total: 299.70);
    expectTotals(299.40, fixed, 0, alreadyPaid: 299.40, discount: 0, total: 299.40);
    expectTotals(333, percent, 10, alreadyPaid: 299.70, discount: 33.30, total: 299.70);
    // A real change to the bill still counts.
    expectTotals(500, fixed, 0, alreadyPaid: 299.70, discount: 0, total: 500);
    expectTotals(200, fixed, 0, alreadyPaid: 299.70, discount: 0, total: 200);
  });

  test('paying the suggested amount clears any balance exactly', () {
    for (final pending in [0.0001, 0.4, 0.5, 199.7, 200.4, 600.0]) {
      final paid = applyPayment(amountToClear(pending), pending);
      expect(paid, (amount: pending, pending: 0.0));
    }
    expect(applyPayment(1000, 600), (amount: 600.0, pending: 0.0));
    expect(applyPayment(100, 600), (amount: 100.0, pending: 500.0));
  });

  test('payments must be more than zero', () {
    for (final text in [null, '', '0', 'abc']) {
      expect(validatePayment(text), isNotNull);
    }
    expect(validatePayment('1'), isNull);
  });

  test('the percentage field ignores malformed or too-large numbers', () {
    String type(String old, String next) => percentInputFormatter
        .formatEditUpdate(TextEditingValue(text: old), TextEditingValue(text: next))
        .text;
    for (final ok in ['', '5', '12.', '12.5', '100']) {
      expect(type('1', ok), ok);
    }
    for (final bad in ['101', '150', '1.2.3', '12.555', '-5', 'x']) {
      expect(type('1', bad), '1');
    }
  });

  test('paise are shown only when there are any', () {
    expect(AppFormatters.formatCurrencyExact(1200), '₹1,200');
    expect(AppFormatters.formatCurrencyExact(0.4), '₹0.40');
  });
}
