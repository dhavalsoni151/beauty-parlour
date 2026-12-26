import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/database/database.dart';
import '../../core/models/package_models.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import 'appointments_tab.dart';
import 'birthdays_tab.dart';
import 'customers_tab.dart';
import 'expenses_tab.dart';
import 'financial_tab.dart';
import 'packages_tab.dart';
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
  List<Map<String, dynamic>> _topServices = [];
  List<Map<String, dynamic>> _topCategories = [];
  List<Map<String, dynamic>> _topCustomers = [];
  List<Map<String, dynamic>> _topReferrers = [];
  List<Map<String, dynamic>> _paymentBreakdown = [];
  List<Map<String, dynamic>> _expenseByCategory = [];
  List<Map<String, dynamic>> _birthdays = [];
  Map<String, dynamic> _appointmentStats = {};
  List<Map<String, dynamic>> _packageSales = [];
  List<Map<String, dynamic>> _packageUsage = [];
  Map<String, dynamic> _packageDiscountSummary = {};
  Map<String, List<Package>> _packageExpiry = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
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

    final now = DateTime.now();
    final mmdd1 = '${now.month.toString().padLeft(2, '0')}-01';
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final mmdd2 = '${now.month.toString().padLeft(2, '0')}-${lastDay.toString().padLeft(2, '0')}';
    _birthdays = await _reportDao.getBirthdaysInRange(mmdd1, mmdd2);
    _appointmentStats = await appointments.getAppointmentStats(
      _currentRange,
    );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Reports'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textHint,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(text: 'Financial'),
            Tab(text: 'Services'),
            Tab(text: 'Customers'),
            Tab(text: 'Expenses'),
            Tab(text: 'Birthdays'),
            Tab(text: 'Appointments'),
            Tab(text: 'Packages'),
          ],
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
                      FinancialTab(summary: _summary, paymentBreakdown: _paymentBreakdown),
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
