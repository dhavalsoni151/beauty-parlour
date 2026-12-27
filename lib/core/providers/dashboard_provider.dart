import 'package:flutter/foundation.dart';
import '../database/database.dart';
import '../models/birthday.dart';
import '../models/reminder_models.dart';
import '../utils/formatters.dart';
import 'load_state.dart';

/// What the home screen shows: today's figures and what needs attention.
class DashboardProvider extends ChangeNotifier with LoadState {
  Map<String, dynamic> _todayStats = {};
  int _pendingBills = 0;
  double _pendingTotal = 0;
  int _dueCount = 0;
  int _birthdayCount = 0;
  int _monthlyCount = 0;
  int _toContact = 0;
  int _products = 0;
  int _lowProducts = 0;

  Map<String, dynamic> get todayStats => _todayStats;
  bool get hasLoaded => _todayStats.isNotEmpty;

  /// Bills of any date that are not fully paid.
  int get pendingBills => _pendingBills;
  double get pendingTotal => _pendingTotal;

  /// Customers the Reminders screen lists.
  int get dueCount => _dueCount;

  /// Birthdays today and in the next few days, not greeted yet.
  int get birthdayCount => _birthdayCount;

  /// Customers whose last visit was on this date a month ago.
  int get monthlyCount => _monthlyCount;

  /// The customers in the three counts above, each counted once.
  int get toContact => _toContact;

  /// Products in use, and those running low.
  int get products => _products;
  int get lowProducts => _lowProducts;

  Future<void> loadDashboard() => load('dashboard', _fetch);

  Future<void> _fetch() async {
    final today = DateRange.today();
    final stats = await ReportDao().getDashboardStats(
      today.start.toIso8601String(),
      today.endExclusive.toIso8601String(),
    );
    final (bills, owed) = await VisitDao().getPendingTotal();

    final reminders = ReminderDao();
    final due = await reminders.findDueNow();
    final monthly = await reminders.findMonthlyAnniversaryCandidates();
    final birthdays = Birthday.upcoming(
      await CustomerDao().getAll(),
      await reminders.lastSent(ReminderType.birthday),
      now: DateTime.now(),
    );
    final products = await ProductDao().getCounts();
    _products = products.all;
    _lowProducts = products.low;
    _pendingBills = bills;
    _pendingTotal = owed;
    _dueCount = due.length;
    _monthlyCount = monthly.length;
    _birthdayCount = birthdays.length;
    _toContact = {
      for (final c in [...due, ...monthly]) c.customer.id,
      for (final b in birthdays) b.customer.id!,
    }.length;
    _todayStats = stats;
  }
}
