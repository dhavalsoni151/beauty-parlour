import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/reports/financial_tab.dart';
import 'package:beauty_parlour/features/reports/report_export.dart';
import 'package:beauty_parlour/features/reports/reports_home_screen.dart';
import 'package:excel/excel.dart' show Excel, IntCellValue, DateCellValue;
import 'package:flutter/material.dart' show Tab;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

void main() {
  final tempDir = useTestDatabase();

  test('each period is compared with a matching one before it', () {
    String before(String label, DateTime start, DateTime end) =>
        DateRange(start: start, end: end, label: label).previous.datesLabel;
    expect(before('Today', DateTime(2026, 3, 1), DateTime(2026, 3, 1)), '28-Feb-2026');
    expect(before('This Week', DateTime(2026, 3, 2), DateTime(2026, 3, 4)),
        '23-Feb-2026 to 25-Feb-2026');
    expect(before('This Month', DateTime(2026, 1), DateTime(2026, 1, 15)),
        '01-Dec-2025 to 15-Dec-2025');
    expect(before('This Month', DateTime(2026, 3), DateTime(2026, 3, 30)),
        '01-Feb-2026 to 28-Feb-2026');
    expect(before('Last Month', DateTime(2026, 2), DateTime(2026, 2, 28)),
        '01-Jan-2026 to 31-Jan-2026');
    expect(before('This Year', DateTime(2026), DateTime(2026, 5, 6)), '01-Jan-2025 to 06-May-2025');
    expect(before('Custom', DateTime(2026, 5, 11), DateTime(2026, 5, 20)),
        '01-May-2026 to 10-May-2026');
  });

  test('a change from zero is an amount, not a percentage', () {
    expect(changeLabel(125, 100), '+25%');
    expect(changeLabel(50, 100), '-50%');
    expect(changeLabel(100.2, 100), '+under 1%');
    expect(changeLabel(0, 100), '-100%');
    expect(changeLabel(500, 0), '+₹500');
    expect(changeLabel(0, 0), 'No change');
  });

  test('every report can be written and read back', () async {
    await addParlourData(package: true);
    await addBill(paid: 400);
    final january = DateRange.custom(DateTime(2026), DateTime(2026, 1, 31));
    for (final kind in ReportKind.values) {
      final sheets = await loadReportSheets(kind, january);
      final file = Excel.decodeBytes(buildReportExcel('Glow & Co', sheets));
      expect(file.tables.keys, [for (final s in sheets) s.name]);
      for (final s in sheets) {
        final rows = file.tables[s.name]!.rows;
        expect('${rows[0].first!.value}', 'Glow & Co');
        expect(rows.length, 4 + s.rows.length, reason: s.name);
        for (final row in s.rows) {
          expect(row.length, s.columns.length, reason: s.name);
        }
      }
    }
  });

  test('the export holds the figures of the chosen period, and complete lists', () async {
    for (var i = 0; i < 25; i++) {
      await addBill(paid: 400, customerId: await CustomerDao()
              .insert(Customer(name: '=Customer $i', createdDate: billDate)));
    }
    await addBill(total: 300, date: '2025-12-20T10:00:00.000');
    final january = DateRange(
        start: DateTime(2026), end: DateTime(2026, 1, 20), label: 'This Month');

    final summary = (await loadReportSheets(ReportKind.financial, january)).first;
    expect(summary.columns.skip(1), ['01-Jan-2026 to 20-Jan-2026', '01-Dec-2025 to 20-Dec-2025']);
    expect(summary.rows, containsAllInOrder([
      ['Net sales', 25000.0, 300.0],
      ['Collected', 10000.0, 0.0],
    ]));

    final sheets = await loadReportSheets(ReportKind.customers, january);
    expect(sheets.first.rows.length, 25);
    final rows = Excel.decodeBytes(buildReportExcel('Glow', sheets)).tables['Customers']!.rows;
    expect('${rows[4][0]!.value}', startsWith('=Customer'));
    expect(rows[4][1]!.value, const IntCellValue(1));
    expect(rows[4][4]!.value.toString(), startsWith('600'));
    expect(rows[4][6]!.value, isA<DateCellValue>());
  });

  testWidgets('the open report is shared as an Excel file', (tester) async {
    final shared = <Map<Object?, Object?>>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'),
        (call) async {
      shared.add(call.arguments as Map<Object?, Object?>);
      return 'com.whatsapp';
    });
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => tempDir().path);
    await tester.runAsync(
        () => addBill(date: DateTime.now().toIso8601String()));
    await openScreen(tester, const ReportsHomeScreen());
    expect(find.text('Compared With Previous Period'), findsOneWidget);
    expect(find.text('+₹1,000'), findsOneWidget);

    await tester.tap(find.widgetWithText(Tab, 'Expenses'));
    await settleApp(tester);
    await tester.tap(find.byTooltip('Export to Excel'));
    for (var i = 0; i < 20 && shared.isEmpty; i++) {
      await settleApp(tester);
    }
    final path = (shared.single['paths'] as List).single as String;
    expect(path, contains('Expenses-${isoDate(DateRange.thisMonth().start)}'));
    expect(Excel.decodeBytes(File(path).readAsBytesSync()).tables.keys, ['Expenses']);
  });
}
