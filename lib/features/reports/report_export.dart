import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../../core/l10n/l10n.dart';
import '../../core/database/database.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/gst.dart';
import '../../core/models/visit_models.dart';
import '../../core/utils/formatters.dart';
import 'busy_times_tab.dart' show weekdayNames;

/// The reports, in the order of their tabs.
enum ReportKind {
  financial('Financial'),
  services('Services'),
  customers('Customers'),
  expenses('Expenses'),
  birthdays('Birthdays'),
  appointments('Appointments'),
  busyTimes('Busy Times'),
  packages('Packages'),
  products('Products'),
  staff('Staff');

  final String _label;
  String get label => tr(_label);
  const ReportKind(this._label);

  /// The feature whose records it is about, if it can be hidden.
  AppFeature? get feature => switch (this) {
    expenses => AppFeature.expenses,
    birthdays => AppFeature.reminders,
    appointments => AppFeature.appointments,
    packages => AppFeature.packages,
    products => AppFeature.products,
    staff => AppFeature.staff,
    financial || services || customers || busyTimes => null,
  };
}

/// One sheet of an exported report. A cell is text, a whole number, an amount
/// of money (double), a date or empty.
class ReportSheet {
  final String name;

  /// What the figures cover. Some lists don't follow the chosen period.
  final String covers;
  final List<String> columns;
  final List<List<Object?>> rows;
  const ReportSheet(this.name, this.covers, this.columns, this.rows);
}

double _money(Object? value) => (value as num? ?? 0).toDouble();
int _count(Object? value) => (value as num? ?? 0).toInt();
DateTime? _date(Object? value) => DateTime.tryParse(value as String? ?? '');

/// Reads the figures of [kind] for [range]. Lists are complete, where the
/// screen shows only the top of them.
Future<List<ReportSheet>> loadReportSheets(
  ReportKind kind,
  DateRange range, {
  String serviceSort = 'revenue',
  String customerSort = 'revenue',
  DateTime? now,
}) async {
  const all = -1; // No limit, in SQLite.
  final reports = ReportDao();
  final packages = PackageDao();
  final start = range.start.toIso8601String();
  final end = range.endExclusive.toIso8601String();
  final period = range.datesLabel;
  final today = now ?? DateTime.now();

  switch (kind) {
    case ReportKind.financial:
      final before = range.previous;
      final current = await reports.getDashboardStats(start, end);
      final invoices = await GstDao().getInvoices(start, end);
      final previous = await reports.getDashboardStats(
        before.start.toIso8601String(),
        before.endExclusive.toIso8601String(),
      );
      return [
        ReportSheet(
          'Summary',
          period,
          ['Figure', period, before.datesLabel],
          [
            for (final (label, key) in const [
              ('Billed before discounts', 'gross_sales'),
              ('Of which products', 'product_sales'),
              ('Discounts', 'total_discounts'),
              ('Loyalty rewards used', 'total_rewards'),
              ('Net sales', 'net_sales'),
              ('Collected', 'collected'),
              ('Of which paid in advance', 'prepaid_received'),
              ('Bills paid from earlier money', 'prepaid_used'),
              ('Still to pay', 'pending'),
              ('Written off', 'written_off'),
              ('Expenses', 'total_expenses'),
              ('Profit (collected − expenses)', 'profit'),
            ])
              [label, _money(current[key]), _money(previous[key])],
            ['Bills', _count(current['visit_count']), _count(previous['visit_count'])],
          ],
        ),
        ReportSheet(
          'Payment methods',
          period,
          ['Method', 'Collected'],
          [
            for (final row in await reports.getPaymentMethodBreakdown(start, end))
              [
                PaymentMethodX.fromString(row['payment_method'] as String? ?? 'OTHER').label,
                _money(row['total']),
              ],
          ],
        ),
        if (invoices.isNotEmpty) ...[
          ReportSheet(
            'GST',
            period,
            ['Rate', 'Taxable value', 'CGST', 'SGST', 'Total'],
            [
              for (final r in gstByRate(invoices))
                [r.rate, r.taxable, r.cgst, r.cgst, r.total],
            ],
          ),
          ReportSheet(
            'GST invoices',
            period,
            ['Invoice', 'Date', 'Customer', 'Rate', 'Taxable value', 'CGST', 'SGST', 'Total'],
            [
              for (final i in invoices)
                if (i.isCancelled)
                  [i.number, _date(i.date), i.customer, 'Cancelled', 0.0, 0.0, 0.0, 0.0]
                else
                  for (final p in i.parts)
                    [
                      i.number,
                      _date(i.date),
                      i.customer,
                      p.rateLabel,
                      p.taxable,
                      p.cgst,
                      p.sgst,
                      p.total,
                    ],
            ],
          ),
        ],
      ];
    case ReportKind.services:
      List<Object?> figures(Map<String, dynamic> row) => [
        _count(row['visits']),
        _count(row['quantity']),
        _money(row['revenue']),
        _money(row['avg_price']),
      ];
      const columns = ['Visits', 'Quantity', 'Sales', 'Average price'];
      return [
        ReportSheet(
          'Categories',
          period,
          ['Category', ...columns],
          [
            for (final row in await reports.getTopCategories(
              start,
              end,
              sort: serviceSort,
              limit: all,
            ))
              [row['name'], ...figures(row)],
          ],
        ),
        ReportSheet(
          'Services',
          period,
          ['Category', 'Service type', 'Service', ...columns],
          [
            for (final row in await reports.getTopServices(
              start,
              end,
              sort: serviceSort,
              limit: all,
            ))
              [row['category'], row['service_type'], row['name'], ...figures(row)],
          ],
        ),
        ReportSheet(
          'Less product cost',
          period,
          ['Service', 'Quantity', 'Sales', 'Product cost', 'Sales less product cost'],
          [
            for (final row in await reports.getServiceProfit(start, end))
              [
                row['name'],
                _count(row['quantity']),
                _money(row['revenue']),
                _money(row['cost']),
                _money(row['revenue']) - _money(row['cost']),
              ],
          ],
        ),
      ];
    case ReportKind.customers:
      final summary = await reports.getDashboardStats(start, end);
      return [
        ReportSheet(
          'Customers',
          period,
          ['Customer', 'Visits', 'Billed', 'Collected', 'Still to pay', 'Written off', 'Last visit'],
          [
            for (final row in await reports.getTopCustomers(
              start,
              end,
              orderBy: customerSort,
              limit: all,
            ))
              [
                row['name'],
                _count(row['visit_count']),
                _money(row['billed']),
                _money(row['collected']),
                _money(row['pending']),
                _money(row['written_off']),
                _date(row['last_visit']),
              ],
          ],
        ),
        ReportSheet(
          'New and returning',
          period,
          ['Figure', 'Customers'],
          [
            ['New customers', _count(summary['new_customers'])],
            ['Returning customers', _count(summary['returning_customers'])],
          ],
        ),
        ReportSheet(
          'Referrers',
          period,
          ['Referred by', 'New customers'],
          [
            for (final row in await reports.getTopReferrers(start, end, limit: all))
              [row['name'], _count(row['referred'])],
          ],
        ),
        ReportSheet(
          'Lost regular customers',
          'On ${AppFormatters.formatDate(today)}',
          ['Customer', 'Phone', 'Last visit', 'Usual days between visits'],
          [
            for (final c in await ReminderDao().findLostRegulars())
              [c.name, c.phone, c.lastVisit, c.usualGap],
          ],
        ),
      ];
    case ReportKind.expenses:
      return [
        ReportSheet(
          'Expenses',
          period,
          ['Category', 'Amount'],
          [
            for (final row in await reports.getExpenseByCategory(start, end))
              [row['name'], _money(row['total'])],
          ],
        ),
      ];
    case ReportKind.birthdays:
      final (from, to) = monthDays(today);
      return [
        ReportSheet(
          'Birthdays',
          AppFormatters.formatMonthYear(today),
          ['Customer', 'Phone', 'Birthday'],
          [
            for (final row in await reports.getBirthdaysInRange(from, to))
              [
                row['name'],
                row['phone'],
                AppFormatters.formatBirthDate(row['birth_date'] as String?),
              ],
          ],
        ),
      ];
    case ReportKind.appointments:
      final stats = await reports.getAppointmentStats(start, end);
      return [
        ReportSheet(
          'Appointments',
          period,
          ['Status', 'Appointments'],
          [
            for (final (label, key) in const [
              ('Still to come', 'pending_count'),
              ('Completed', 'completed_count'),
              ('Missed', 'not_attended_count'),
              ('Cancelled', 'cancelled_count'),
              ('Total', 'total_appointments'),
            ])
              [label, _count(stats[key])],
          ],
        ),
      ];
    case ReportKind.busyTimes:
      final visits = await reports.getVisitsByWeekday(start, end);
      final bookings = await reports.getAppointmentsByHour(start, end);
      return [
        ReportSheet(
          'Visits by day',
          period,
          ['Day', 'Visits', 'Days in period'],
          [
            for (final MapEntry(key: day, value: name) in weekdayNames.entries)
              [name, visits[day] ?? 0, range.countWeekday(day)],
          ],
        ),
        ReportSheet(
          'Appointments by hour',
          period,
          ['Start hour', 'Appointments'],
          [
            for (final hour in bookings.keys.toList()..sort())
              [AppFormatters.formatHour(hour), bookings[hour]],
          ],
        ),
      ];
    case ReportKind.products:
      return [
        ReportSheet(
          'Products',
          period,
          ['Product', 'Sold', 'Sales', 'Cost', 'Sales less cost'],
          [
            for (final row in await reports.getProductSales(start, end))
              [
                row['name'],
                _count(row['quantity']),
                _money(row['revenue']),
                _money(row['cost']),
                _money(row['revenue']) - _money(row['cost']),
              ],
          ],
        ),
      ];
    case ReportKind.staff:
      return [
        ReportSheet(
          'Staff',
          period,
          ['Person', 'Services', 'Visits', 'Sales', 'Commission'],
          [
            for (final row in await reports.getStaffSales(start, end))
              [
                row['name'] ?? 'No one chosen',
                _count(row['quantity']),
                _count(row['visits']),
                _money(row['revenue']),
                _money(row['commission']),
              ],
          ],
        ),
      ];
    case ReportKind.packages:
      final expiry = await packages.getExpiryReport(isoDate(today));
      return [
        ReportSheet(
          'Package sales',
          period,
          ['Package', 'Times used', 'Normal value', 'Sales', 'Discount'],
          [
            for (final row in await packages.getPackageSalesReport(startDate: start, endDate: end))
              [
                row['package_name'],
                _count(row['times_used']),
                _money(row['normal_value']),
                _money(row['revenue']),
                _money(row['discount']),
              ],
          ],
        ),
        ReportSheet(
          'Package expiry',
          'On ${AppFormatters.formatDate(today)}',
          ['Package', 'Status', 'Expires'],
          [
            for (final (key, label) in const [
              ('expiringSoon', 'Expiring soon'),
              ('expired', 'Expired'),
            ])
              for (final package in expiry[key]!) [package.name, label, _date(package.expiryDate)],
          ],
        ),
        ReportSheet(
          'Package usage',
          'All dates',
          ['Customer', 'Package', 'Date', 'Amount'],
          [
            for (final row in await packages.getPackageUsageReport())
              [
                row['customer_name'],
                row['package_name'],
                _date(row['visit_date']),
                _money(row['amount']),
              ],
          ],
        ),
      ];
  }
}

/// Writes [sheets] as an Excel file, each under a [title] and what it covers.
Uint8List buildReportExcel(String title, List<ReportSheet> sheets) {
  final excel = Excel.createExcel();
  excel.rename(excel.getDefaultSheet()!, sheets.first.name);
  final bold = CellStyle(bold: true);
  for (final content in sheets) {
    final sheet = excel[content.name];
    var row = 0;
    void write(List<Object?> cells, {CellStyle? style}) {
      for (final (column, cell) in cells.indexed) {
        final (value, format) = switch (cell) {
          null => (null, null),
          int() => (IntCellValue(cell), NumFormat.standard_1),
          double() => (
            DoubleCellValue(double.parse(cell.toStringAsFixed(2))),
            NumFormat.standard_4,
          ),
          DateTime() => (DateCellValue.fromDateTime(cell), NumFormat.standard_15),
          _ => (TextCellValue('$cell'), null),
        };
        if (value == null) continue;
        sheet.updateCell(
          CellIndex.indexByColumnRow(columnIndex: column, rowIndex: row),
          value,
          cellStyle: format == null ? style : CellStyle(numberFormat: format),
        );
      }
      row++;
    }

    write([title], style: bold);
    write([content.covers]);
    row++;
    write(content.columns, style: bold);
    content.rows.forEach(write);
    for (var column = 0; column < content.columns.length; column++) {
      sheet.setColumnWidth(column, column == 0 ? 32 : 24);
    }
  }
  return Uint8List.fromList(excel.encode()!);
}
