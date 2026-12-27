import 'package:flutter/foundation.dart';
import '../database/database.dart';
import '../models/visit_models.dart';
import '../utils/formatters.dart';
import 'load_state.dart';

/// What the home screen shows about today, this month and the latest visits.
class DashboardProvider extends ChangeNotifier with LoadState {
  static const recentVisitCount = 5;

  Map<String, dynamic> _todayStats = {};
  Map<String, dynamic> _monthStats = {};
  Map<String, dynamic> _monthPackageStats = {};
  List<Map<String, dynamic>> _salesTrend = const [];
  List<Map<String, dynamic>> _topServices = const [];
  List<Map<String, dynamic>> _paymentBreakdown = const [];
  List<Visit> _recentVisits = const [];
  DateRange _month = DateRange.thisMonth();
  int _pendingBills = 0;
  double _pendingTotal = 0;
  int _products = 0;
  int _lowProducts = 0;

  Map<String, dynamic> get todayStats => _todayStats;
  bool get hasLoaded => _todayStats.isNotEmpty;

  /// The month the figures below are for.
  DateRange get month => _month;
  Map<String, dynamic> get monthStats => _monthStats;
  Map<String, dynamic> get monthPackageStats => _monthPackageStats;
  List<Map<String, dynamic>> get salesTrend => _salesTrend;
  List<Map<String, dynamic>> get topServices => _topServices;
  List<Map<String, dynamic>> get paymentBreakdown => _paymentBreakdown;

  /// The latest visits, newest first.
  List<Visit> get recentVisits => _recentVisits;

  /// Bills of any date that are not fully paid.
  int get pendingBills => _pendingBills;
  double get pendingTotal => _pendingTotal;

  /// Products in use, and those running low.
  int get products => _products;
  int get lowProducts => _lowProducts;

  Future<void> loadDashboard() => load('dashboard', _fetch);

  Future<void> _fetch() async {
    final reports = ReportDao();
    final today = DateRange.today();
    final month = DateRange.thisMonth();
    final start = month.start.toIso8601String();
    final end = month.endExclusive.toIso8601String();

    final stats = await reports.getDashboardStats(
      today.start.toIso8601String(),
      today.endExclusive.toIso8601String(),
    );
    final monthStats = await reports.getDashboardStats(start, end);
    final packageStats = await PackageDao().getDashboardStats(start, end);
    final trend = await reports.getDailySalesTrend(start, end);
    final services = await reports.getTopServices(start, end, limit: 5);
    final methods = await reports.getPaymentMethodBreakdown(start, end);
    final recent = await VisitDao().getRecentVisits(recentVisitCount);
    final (bills, owed) = await VisitDao().getPendingTotal();
    final products = await ProductDao().getCounts();

    _month = month;
    _monthStats = monthStats;
    _monthPackageStats = packageStats;
    _salesTrend = trend;
    _topServices = services;
    _paymentBreakdown = methods;
    _recentVisits = recent;
    _pendingBills = bills;
    _pendingTotal = owed;
    _products = products.all;
    _lowProducts = products.low;
    _todayStats = stats;
  }
}
