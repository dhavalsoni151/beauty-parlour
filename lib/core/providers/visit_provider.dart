import 'package:flutter/foundation.dart';
import '../database/database.dart';
import '../l10n/l10n.dart';
import '../models/customer_dues.dart';
import '../models/reminder_models.dart';
import '../models/visit_models.dart';
import '../utils/formatters.dart';
import 'load_state.dart';

class VisitProvider extends ChangeNotifier with LoadState {
  final _visitDao = VisitDao();
  final _paymentDao = PaymentDao();
  final _writeOffDao = WriteOffDao();
  final _reportDao = ReportDao();
  final _reminderDao = ReminderDao();

  List<Visit> _visits = [];
  List<Visit> _pendingVisits = [];
  Map<int, DateTime> _lastPaymentReminders = {};

  List<Visit> get visits => _visits;
  List<Visit> get pendingVisits => _pendingVisits;

  CustomerDues duesOf(int customerId) => CustomerDues.of(customerId, _pendingVisits);

  /// When the customer was last reminded to pay, or null if never.
  DateTime? lastPaymentReminder(int customerId) => _lastPaymentReminders[customerId];

  Future<void> loadVisits(
          {int? customerId, String? startDate, String? endDate}) =>
      load('visits', () async {
        _visits = await _visitDao.getVisits(
          customerId: customerId,
          startDate: startDate,
          endDate: endDate,
        );
      });

  Future<void> loadPendingVisits() => load('pending payments', () async {
        _pendingVisits = await _visitDao.getPendingVisits();
        _lastPaymentReminders = await _reminderDao.lastSent(ReminderType.payment);
      });

  Future<void> recordPaymentReminder(CustomerDues dues) async {
    await _reminderDao.insertReminder(Reminder(
      customerId: dues.customerId,
      reminderDate: DateTime.now().toIso8601String(),
      status: ReminderStatus.opened,
      type: ReminderType.payment,
      reason: tr('Payment due: {total}', {'total': AppFormatters.formatCurrencyExact(dues.total)}),
    ));
    await loadPendingVisits();
  }

  Future<Visit?> getLastVisit(int customerId) => _visitDao.getLastVisit(customerId);

  Future<List<int>> getRecentCustomerIds() => _visitDao.getRecentCustomerIds();

  Future<Visit?> getVisit(int id) async {
    return _visitDao.get(id);
  }

  Future<List<Visit>> getVisitsForCustomer(int customerId) async {
    return _visitDao.getVisits(customerId: customerId);
  }

  /// See [VisitDao.getServiceNames].
  Future<Map<int, List<String>>> getServiceNames(int customerId) =>
      _visitDao.getServiceNames(customerId);

  /// Saves a new visit. With [appointmentId], also completes that appointment
  /// (see [VisitDao.insertVisit]).
  Future<int> saveVisit(
      Visit visit, List<VisitService> services, List<Payment> payments,
      {int? appointmentId, BillExtra? extra}) async {
    final id = await _visitDao.insertVisit(visit, services, payments,
        appointmentId: appointmentId, extra: extra);
    await _refreshLists();
    return id;
  }

  /// Edits an existing visit's services/discount/notes. Payments already
  /// recorded are left untouched. Throws [BillException] if the edit isn't
  /// allowed (see [VisitDao.updateVisit]).
  Future<void> updateVisit(Visit visit, List<VisitService> services) async {
    await _visitDao.updateVisit(visit, services);
    await _refreshLists();
  }

  /// Records a payment and returns the amount saved (see [PaymentDao.receive]).
  Future<double> receivePayment(
      int visitId, double amount, PaymentMethod method,
      {int? prepaidId, bool keepExtra = false}) async {
    final recorded = await _paymentDao.receive(visitId, amount, method,
        prepaidId: prepaidId, keepExtra: keepExtra);
    await _refreshLists();
    return recorded;
  }

  /// Writes off everything still owed on a visit.
  Future<void> writeOffVisit(int visitId, String reason) async {
    await _writeOffDao.writeOff(visitId, reason);
    await _refreshLists();
  }

  /// Cancels a visit. Returns the appointment that is pending again, if any
  /// (see [VisitDao.cancelVisit]).
  Future<int?> cancelVisit(int visitId, String reason) async {
    final appointmentId = await _visitDao.cancelVisit(visitId, reason);
    await _refreshLists();
    return appointmentId;
  }

  Future<void> cancelPayment(int paymentId, String reason) async {
    await _paymentDao.cancel(paymentId, reason);
    await _refreshLists();
  }

  Future<void> correctPayment(
      int paymentId, String reason, double amount, PaymentMethod method) async {
    await _paymentDao.correct(paymentId, reason, amount, method);
    await _refreshLists();
  }

  Future<void> _refreshLists() async {
    await loadVisits();
    await loadPendingVisits();
  }

  /// All write-offs on a visit, including reversed ones.
  Future<List<WriteOff>> getWriteOffs(int visitId) =>
      _writeOffDao.getForVisit(visitId);

  /// Puts a written-off balance back on the bill.
  Future<void> reverseWriteOff(int visitId) async {
    await _writeOffDao.reverseForVisit(visitId);
    await _refreshLists();
  }

  // ── Report passthroughs (used by dashboards/report screens) ────────────────

  Future<List<Map<String, dynamic>>> getDailySalesTrend(DateRange range) {
    return _reportDao.getDailySalesTrend(
        range.start.toIso8601String(), range.endExclusive.toIso8601String());
  }

  Future<List<Map<String, dynamic>>> getTopServices(DateRange range,
      {String? categoryName,
      String? serviceTypeName,
      bool serviceTypeIsNull = false,
      String sort = 'revenue',
      int limit = 20}) {
    return _reportDao.getTopServices(
      range.start.toIso8601String(),
      range.endExclusive.toIso8601String(),
      categoryName: categoryName,
      serviceTypeName: serviceTypeName,
      serviceTypeIsNull: serviceTypeIsNull,
      sort: sort,
      limit: limit,
    );
  }

  Future<List<Map<String, dynamic>>> getTopCategories(DateRange range,
      {String sort = 'revenue', int limit = 50}) {
    return _reportDao.getTopCategories(
      range.start.toIso8601String(),
      range.endExclusive.toIso8601String(),
      sort: sort,
      limit: limit,
    );
  }

  Future<List<Map<String, dynamic>>> getTopServiceTypes(
      DateRange range, String categoryName,
      {String sort = 'revenue', int limit = 50}) {
    return _reportDao.getTopServiceTypes(
      range.start.toIso8601String(),
      range.endExclusive.toIso8601String(),
      categoryName: categoryName,
      sort: sort,
      limit: limit,
    );
  }

  Future<List<Map<String, dynamic>>> getPaymentMethodBreakdown(DateRange range) {
    return _reportDao.getPaymentMethodBreakdown(
        range.start.toIso8601String(), range.endExclusive.toIso8601String());
  }

  Future<List<Map<String, dynamic>>> getTopCustomers(DateRange range,
      {String orderBy = 'revenue', int limit = 20}) {
    return _reportDao.getTopCustomers(
      range.start.toIso8601String(),
      range.endExclusive.toIso8601String(),
      orderBy: orderBy,
      limit: limit,
    );
  }

  Future<Map<String, dynamic>> getDashboardStats(DateRange range) {
    return _reportDao.getDashboardStats(
        range.start.toIso8601String(), range.endExclusive.toIso8601String());
  }

  Future<List<Map<String, dynamic>>> getExpenseByCategory(DateRange range) {
    return _reportDao.getExpenseByCategory(
        range.start.toIso8601String(), range.endExclusive.toIso8601String());
  }
}
