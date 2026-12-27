import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/brand.dart';
import 'package:beauty_parlour/core/models/gst.dart';
import 'package:beauty_parlour/core/models/product.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/reports/report_export.dart';
import 'package:beauty_parlour/features/settings/gst_screen.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:beauty_parlour/shared/utils/bill_receipt.dart';
import 'package:beauty_parlour/shared/utils/brand_pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

const _number = '27AAPFU0939F1ZV'; // a made-up but valid number

Future<void> _set(Map<String, String> settings) async {
  for (final MapEntry(:key, :value) in settings.entries) {
    await SettingsDao().setSetting(key, value);
  }
}

Future<void> _turnOn() => _set({GstSettings.onKey: 'true', GstSettings.numberKey: _number});

Future<int> _bill(double service,
    {Product? product, double discount = 0, String date = billDate}) async {
  final customer = await addBillCustomer();
  final bill = BillDraft();
  bill.lines.add(BillLine(service: billService(service), price: service));
  if (product != null) bill.addProduct(product);
  bill.setDiscount(discount);
  return VisitDao().insertVisit(
      bill.toVisit(customerId: customer, visitDate: date, createdDate: date),
      [for (final l in bill.lines) l.toVisitService(date)], const []);
}

Future<Product> _product(String name, double price, {double? rate}) async {
  final id = await ProductDao()
      .save(Product(name: name, price: price, gstRate: rate, createdDate: billDate));
  return (await ProductDao().get(id))!;
}

Future<void> _edit(int id, void Function(BillDraft bill) change) async {
  final bill = BillDraft.edit((await VisitDao().get(id))!);
  change(bill);
  await VisitDao().updateVisit(
      bill.toVisit(
          customerId: bill.editing!.customerId, visitDate: billDate, createdDate: billDate),
      [for (final l in bill.lines) l.toVisitService(billDate)]);
}

Future<List<(double, double, double, double)>> _parts(int id) async => [
      for (final p in (await VisitDao().get(id))!.gst) (p.rate, p.taxable, p.cgst, p.total),
    ];

void main() {
  useTestDatabase();

  test('a GSTIN is checked, and the year starts in April', () {
    expect(isGstNumber(_number), isTrue);
    for (final wrong in ['27AAPFU0939F1ZX', '27AAPFU0993F1ZV', '27aapfu0939f1zv', '27AAPFU', '']) {
      expect(isGstNumber(wrong), isFalse, reason: wrong);
    }
    expect(invoiceNumber('INV', financialYear(DateTime(2027, 3, 31)), 7), 'INV/26-27/0007');
    expect(invoiceNumber('INV', financialYear(DateTime(2027, 4)), 1), 'INV/27-28/0001');
    expect(invoiceNumber('ABCD', 2099, 12345), hasLength(16));
  });

  test('bills are plain until it is on, and stay plain', () async {
    final old = await _bill(1000);
    await _turnOn();
    await _edit(old, (bill) => bill.lines.single.quantity = 2);
    final visit = (await VisitDao().get(old))!;
    expect((visit.isInvoice, visit.gst.length, visit.services.single.gstRate), (false, 0, null));
    expect(await GstDao().getInvoices('2026-01-01', '2026-02-01'), isEmpty);
  });

  test('the tax is inside the price, at the rate of each line', () async {
    await _turnOn();
    final id = await _bill(1050,
        product: await _product('Shampoo', 118), discount: 0);
    expect((await VisitDao().get(id))!.finalTotal, 1168);
    expect(await _parts(id), [(5, 1000, 25, 1050), (18, 100, 9, 118)]);
    final own = await _bill(1050, product: await _product('Hair Oil', 105, rate: 5));
    expect(await _parts(own), [(5, 1100, 27.5, 1155)]);
  });

  test('a discount is shared out, and the parts add up to the total', () async {
    await _turnOn();
    final id = await _bill(700, product: await _product('Cream', 333), discount: 100);
    final visit = (await VisitDao().get(id))!;
    expect(visit.finalTotal, 933);
    expect(visit.gst.fold(0.0, (t, p) => t + p.total), closeTo(933, 0.001));
    for (final p in visit.gst) {
      expect(p.taxable + p.cgst + p.sgst, closeTo(p.total, 0.001));
    }
  });

  test('numbers follow on within a year, and none is used twice', () async {
    await _turnOn();
    final first = await _bill(100);
    final second = await _bill(100);
    await VisitDao().cancelVisit(second, 'Mistake');
    final third = await _bill(100);
    final next = await _bill(100, date: '2026-04-01T10:00:00.000');
    expect([
      for (final id in [first, second, third, next]) (await VisitDao().get(id))!.invoiceNumber,
    ], ['INV/25-26/0001', 'INV/25-26/0002', 'INV/25-26/0003', 'INV/26-27/0001']);

    final invoices = await GstDao().getInvoices('2026-01-01', '2026-02-01');
    expect([for (final i in invoices) i.isCancelled], [false, true, false]);
    expect(gstByRate(invoices).single.total, 200);
    final sheets = await loadReportSheets(ReportKind.financial,
        DateRange(start: DateTime(2026), end: DateTime(2026, 1, 31), label: 'January'));
    expect(sheets.last.name, 'GST invoices');
    expect(sheets.last.rows[1].take(4).last, 'Cancelled');
  });

  test('an invoice keeps its rates, number and GSTIN', () async {
    await _turnOn();
    final id = await _bill(1050);
    await _set({GstSettings.serviceRateKey: '18', GstSettings.onKey: 'false'});
    await _edit(id, (bill) {
      bill.lines.single.quantity = 2;
      bill.lines.add(BillLine(service: billService(118), price: 118));
    });
    expect(await _parts(id), [(5, 2000, 50, 2100), (18, 100, 9, 118)]);
    final visit = (await VisitDao().get(id))!;
    expect((visit.invoiceNumber, visit.gstNumber), ('INV/25-26/0001', _number));
    expect((await VisitDao().get(await _bill(100)))!.isInvoice, isFalse);
  });

  test('the invoice can be sent as a message and a PDF', () async {
    await _turnOn();
    final visit = (await VisitDao().get(await _bill(1050)))!;
    expect(billMessage(visit, 'Rose'), contains('Total: ₹1,050 (with ₹50 GST)'));
    Future<ByteData> font(String name) async =>
        ByteData.sublistView(await File('assets/fonts/$name.ttf').readAsBytes());
    final brand = BrandPdf(Brand.fromSettings({'parlour_name': 'Rose'}),
        regular: await font('Roboto-Regular'), bold: await font('Roboto-Bold'));
    final pdf = await buildReceiptPdf(brand, visit, serviceCode: '9997');
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
  });

  test('invoices are in a backup, and version 28 gets them', () async {
    await _turnOn();
    final id = await _bill(1050);
    await BackupService().importData(await BackupService().exportAllData());
    expect(await _parts(id), [(5, 1000, 25, 1050)]);

    final db = await AppDatabase.instance.database;
    await db.execute('DROP INDEX idx_visits_invoice');
    for (final column in ['gst_number', 'invoice_number', 'invoice_year', 'invoice_sequence']) {
      await db.execute('ALTER TABLE visits DROP COLUMN $column');
    }
    for (final table in ['products', 'visit_services', 'visit_products']) {
      await db.execute('ALTER TABLE $table DROP COLUMN gst_rate');
    }
    await db.execute('PRAGMA user_version = 28');
    await AppDatabase.instance.close();
    expect((await VisitDao().get(id))!.isInvoice, isFalse);
    expect(await _parts(await _bill(1050)), [(5, 1000, 25, 1050)]);
  });

  testWidgets('it can only be turned on with a valid GSTIN', (tester) async {
    await openScreen(tester, const GstScreen());
    await tester.tap(find.text('Make GST Invoices'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextFormField, 'Your GSTIN *');
    await tester.enterText(field, '27aapfu0939f1zx');
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(find.textContaining('There is a mistake in this number'), findsOneWidget);
    await tester.enterText(field, _number.toLowerCase());
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    await tester.runAsync(
        () async => expect(GstSettings.from(await SettingsDao().getSettings()).isOn, isTrue));
  });
}
