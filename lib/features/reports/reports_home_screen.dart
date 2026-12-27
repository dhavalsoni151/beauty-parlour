import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/gst.dart';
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
import 'products_tab.dart';
import 'report_export.dart';
import 'services_tab.dart';
import 'staff_tab.dart';

/// All figures on this screen come from SQL aggregation in [ReportDao]
/// (COUNT/SUM/GROUP BY) — rows are never loaded into Dart and summed by hand.
class ReportsHomeScreen extends StatefulWidget {
  const ReportsHomeScreen({super.key});

  @override
  State<ReportsHomeScreen> createState() => _ReportsHomeScreenState();
}

class _ReportsHomeScreenState extends State<ReportsHomeScreen>
    with TickerProviderStateMixin, LoadsData {
  final _reportDao = ReportDao();
  final _packageDao = PackageDao();
  TabController? _tabs;

  /// The reports of features that aren't hidden.
  List<ReportKind> _kinds = [];

  DateRange _currentRange = DateRange.thisMonth();
  String _startDate = DateRange.thisMonth().start.toIso8601String();
  String _endDate = DateRange.thisMonth().endExclusive.toIso8601String();

  // Sort selections (kept distinct: Most Popular vs Highest Revenue vs Avg).
  String _serviceSort = 'revenue';
  String _customerSort = 'revenue';

  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _previous = {};
  List<Map<String, dynamic>> _salesTrend = [];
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
  List<Map<String, dynamic>> _productSales = [];
  List<Map<String, dynamic>> _staffSales = [];
  List<Map<String, dynamic>> _packageUsage = [];
  List<GstInvoice> _invoices = [];
  Map<String, dynamic> _packageDiscountSummary = {};
  Map<String, List<Package>> _packageExpiry = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadReports();
    });
  }

  /// Makes the tabs again when a feature was hidden or shown meanwhile, and
  /// stays on the same report if it is still there.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final hidden = context.watch<SettingsProvider>().hiddenFeatures;
    final kinds = [
      for (final k in ReportKind.values)
        if (!hidden.contains(k.feature)) k,
    ];
    if (listEquals(kinds, _kinds)) return;
    final open = _tabs == null ? -1 : kinds.indexOf(_kinds[_tabs!.index]);
    _kinds = kinds;
    _tabs?.dispose();
    _tabs = TabController(length: kinds.length, vsync: this, initialIndex: open < 0 ? 0 : open);
  }

  @override
  void dispose() {
    _tabs?.dispose();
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
    _invoices = await GstDao().getInvoices(_startDate, _endDate);
    _salesTrend = await _reportDao.getDailySalesTrend(_startDate, _endDate);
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
    _appointmentStats = await appointments.getAppointmentStats(_currentRange);
    _visitsByWeekday = await _reportDao.getVisitsByWeekday(_startDate, _endDate);
    _bookingsByHour = await _reportDao.getAppointmentsByHour(_startDate, _endDate);
    _staffSales = await _reportDao.getStaffSales(_startDate, _endDate);
    _productSales = await _reportDao.getProductSales(_startDate, _endDate);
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
    final kind = _kinds[_tabs!.index];
    final range = _currentRange;
    final parlour = context.read<SettingsProvider>().brand.name;
    await trySave(context, () => inEnglish(() async {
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
    }), failure: tr('The report could not be exported. Please try again.'));
    if (mounted) setState(() => _isExporting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        title: Text(tr('Reports')),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_rounded),
            tooltip: tr('Export to Excel'),
            onPressed: isLoading || loadFailed || _isExporting ? null : _export,
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          labelColor: context.brandColor,
          unselectedLabelColor: context.colors.textSecondary,
          indicatorColor: context.brandColor,
          tabs: [for (final kind in _kinds) Tab(text: kind.label)],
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
          if (isLoading) LinearProgressIndicator(color: context.brandColor),
          Expanded(
            child: loadFailed
                ? LoadError(onRetry: retryLoad)
                : TabBarView(
                    controller: _tabs,
                    children: [for (final kind in _kinds) _report(kind)],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _report(ReportKind kind) => switch (kind) {
    ReportKind.financial => FinancialTab(
      summary: _summary,
      previous: _previous,
      previousDates: _currentRange.previous.datesLabel,
      paymentBreakdown: _paymentBreakdown,
      invoices: _invoices,
      salesTrend: _salesTrend,
      range: _currentRange,
      isThisMonth: _currentRange.label == 'This Month',
      showExpenses: context.shows(AppFeature.expenses),
    ),
    ReportKind.services => ServicesTab(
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
    ReportKind.customers => CustomersTab(
      topCustomers: _topCustomers,
      topReferrers: _topReferrers,
      summary: _summary,
      sort: _customerSort,
      onSortChanged: (s) {
        setState(() => _customerSort = s);
        _loadReports();
      },
    ),
    ReportKind.expenses => ExpensesTab(expenseByCategory: _expenseByCategory, summary: _summary),
    ReportKind.birthdays => BirthdaysTab(birthdays: _birthdays),
    ReportKind.appointments => AppointmentsTab(stats: _appointmentStats),
    ReportKind.busyTimes => BusyTimesTab(
      visitsByWeekday: _visitsByWeekday,
      bookingsByHour: _bookingsByHour,
      showHours: context.shows(AppFeature.appointments),
      range: _currentRange,
    ),
    ReportKind.staff => StaffTab(sales: _staffSales),
    ReportKind.products => ProductsTab(sales: _productSales),
    ReportKind.packages => PackagesTab(
      sales: _packageSales,
      usage: _packageUsage,
      discountSummary: _packageDiscountSummary,
      expiry: _packageExpiry,
    ),
  };
}
