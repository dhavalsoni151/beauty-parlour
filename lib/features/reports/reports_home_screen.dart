import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../core/database/database.dart';
import '../../core/models/package_models.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import 'appointments_tab.dart';
import 'birthdays_tab.dart';
import 'busy_times_tab.dart';
import 'customers_tab.dart';
import 'expenses_tab.dart';
import 'financial_tab.dart';
import 'packages_tab.dart';
import 'report_export.dart';
import 'services_tab.dart';

/// All figures on this screen come from SQL aggregation in [ReportDao]
/// (COUNT/SUM/GROUP BY) — rows are never loaded into Dart and summed by hand.
class ReportsHomeScreen extends StatefulWidget {
  const ReportsHomeScreen({super.key});

  @override
  State<ReportsHomeScreen> createState() => _ReportsHomeScreenState();
}

class _ReportsHomeScreenState extends State<ReportsHomeScreen>
    with SingleTickerProviderStateMixin, LoadsData {
  final _reportDao = ReportDao();
  final _packageDao = PackageDao();
  late TabController _tabController;

  DateRange _currentRange = DateRange.thisMonth();
  String _startDate = DateRange.thisMonth().start.toIso8601String();
  String _endDate = DateRange.thisMonth().endExclusive.toIso8601String();

  // Sort selections (kept distinct: Most Popular vs Highest Revenue vs Avg).
  String _serviceSort = 'revenue';
  String _customerSort = 'revenue';

  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _previous = {};
  bool _isExporting = false;
  List<Map<String, dynamic>> _topServices = [];
  List<Map<String, dynamic>> _topCategories = [];
  List<Map<String, dynamic>> _topCustomers = [];
  List<Map<String, dynamic>> _topReferrers = [];
  List<Map<String, dynamic>> _paymentBreakdown = [];
  List<Map<String, dynamic>> _expenseByCategory = [];
  List<Map<String, dynamic>> _birthdays = [];
  Map<String, dynamic> _appointmentStats = {};
  Map<int, int> _visitsByWeekday = {};
  Map<int, int> _bookingsByHour = {};
  List<Map<String, dynamic>> _packageSales = [];
  List<Map<String, dynamic>> _packageUsage = [];
  Map<String, dynamic> _packageDiscountSummary = {};
  Map<String, List<Package>> _packageExpiry = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: ReportKind.values.length, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadReports();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadReports() => loadData(_fetch);

  Future<void> _fetch() async {
    final appointments = context.read<AppointmentProvider>();
    _summary = await _reportDao.getDashboardStats(_startDate, _endDate);
    final before = _currentRange.previous;
    _previous = await _reportDao.getDashboardStats(
      before.start.toIso8601String(),
      before.endExclusive.toIso8601String(),
    );
    _topServices = await _reportDao.getTopServices(
      _startDate,
      _endDate,
      sort: _serviceSort,
      limit: 15,
    );
    _topCategories = await _reportDao.getTopCategories(_startDate, _endDate, sort: _serviceSort);
    _topCustomers = await _reportDao.getTopCustomers(_startDate, _endDate, orderBy: _customerSort);
    _topReferrers = await _reportDao.getTopReferrers(_startDate, _endDate);
    _paymentBreakdown = await _reportDao.getPaymentMethodBreakdown(_startDate, _endDate);
    _expenseByCategory = await _reportDao.getExpenseByCategory(_startDate, _endDate);

    final (from, to) = monthDays(DateTime.now());
    _birthdays = await _reportDao.getBirthdaysInRange(from, to);
    _appointmentStats = await appointments.getAppointmentStats(
      _currentRange,
    );
    _visitsByWeekday = await _reportDao.getVisitsByWeekday(_startDate, _endDate);
    _bookingsByHour = await _reportDao.getAppointmentsByHour(_startDate, _endDate);
    _packageSales = await _packageDao.getPackageSalesReport(
      startDate: _startDate,
      endDate: _endDate,
    );
    _packageUsage = await _packageDao.getPackageUsageReport();
    _packageDiscountSummary = await _packageDao.getPackageDiscountSummary(
      startDate: _startDate,
      endDate: _endDate,
    );
    _packageExpiry = await _packageDao.getExpiryReport(
      DateTime.now().toIso8601String().substring(0, 10),
    );
  }

  /// Shares the open report for the chosen period as an Excel file.
  Future<void> _export() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    final kind = ReportKind.values[_tabController.index];
    final range = _currentRange;
    final parlour = context.read<SettingsProvider>().brand.name;
    await trySave(context, () async {
      final sheets = await loadReportSheets(
        kind,
        range,
        serviceSort: _serviceSort,
        customerSort: _customerSort,
      );
      final title = '$parlour: ${kind.label} report';
      const type = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(buildReportExcel(title, sheets), mimeType: type)],
          fileNameOverrides: [
            // Birthdays are always those of the current month.
            kind == ReportKind.birthdays
                ? 'Birthdays-${isoDate(DateTime.now())}.xlsx'
                : '${kind.label.replaceAll(' ', '-')}-${isoDate(range.start)}-to-${isoDate(range.end)}.xlsx',
          ],
          subject: title,
        ),
      );
    }, failure: 'The report could not be exported. Please try again.');
    if (mounted) setState(() => _isExporting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            tooltip: 'Export to Excel',
            onPressed: isLoading || loadFailed || _isExporting ? null : _export,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textHint,
          indicatorColor: AppColors.primary,
          tabs: [for (final kind in ReportKind.values) Tab(text: kind.label)],
        ),
      ),
      body: Column(
        children: [
          DateRangeSelector(
            onRangeSelected: (s, e, label) {
              _currentRange = DateRange(
                start: DateTime.parse(s),
                end: DateTime.parse(e).subtract(const Duration(days: 1)),
                label: label,
              );
              _startDate = s;
              _endDate = e;
              _loadReports();
            },
          ),
          const SizedBox(height: 8),
          if (isLoading) const LinearProgressIndicator(color: AppColors.primary),
          Expanded(
            child: loadFailed
                ? LoadError(onRetry: retryLoad)
                : TabBarView(
                    controller: _tabController,
                    children: [
                      FinancialTab(
                        summary: _summary,
                        previous: _previous,
                        previousDates: _currentRange.previous.datesLabel,
                        paymentBreakdown: _paymentBreakdown,
                      ),
                      ServicesTab(
                        topServices: _topServices,
                        topCategories: _topCategories,
                        sort: _serviceSort,
                        onSortChanged: (s) {
                          setState(() => _serviceSort = s);
                          _loadReports();
                        },
                        startDate: _startDate,
                        endDate: _endDate,
                      ),
                      CustomersTab(
                        topCustomers: _topCustomers,
                        topReferrers: _topReferrers,
                        summary: _summary,
                        sort: _customerSort,
                        onSortChanged: (s) {
                          setState(() => _customerSort = s);
                          _loadReports();
                        },
                      ),
                      ExpensesTab(expenseByCategory: _expenseByCategory, summary: _summary),
                      BirthdaysTab(birthdays: _birthdays),
                      AppointmentsTab(stats: _appointmentStats),
                      BusyTimesTab(
                        visitsByWeekday: _visitsByWeekday,
                        bookingsByHour: _bookingsByHour,
                        range: _currentRange,
                      ),
                      PackagesTab(
                        sales: _packageSales,
                        usage: _packageUsage,
                        discountSummary: _packageDiscountSummary,
                        expiry: _packageExpiry,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
