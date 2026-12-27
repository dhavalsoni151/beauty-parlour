import 'package:flutter/foundation.dart';

import '../database/database.dart';
import '../models/appointment_models.dart';
import '../models/visit_models.dart';
import '../services/notification_service.dart';
import '../utils/formatters.dart';
import 'load_state.dart';

class AppointmentProvider extends ChangeNotifier with LoadState {
  AppointmentProvider({NotificationService? notifications})
      : _notifications = notifications ?? NotificationService.instance;

  final _appointmentDao = AppointmentDao();
  final _serviceDao = ServiceDao();
  final _categoryDao = CategoryDao();
  final _serviceTypeDao = ServiceTypeDao();
  final _reportDao = ReportDao();
  final NotificationService _notifications;

  List<Appointment> _appointments = [];
  List<Appointment> _upcomingAppointments = [];

  DateTime? _lastDateFilter;
  String? _lastStartDate;
  String? _lastEndDate;
  AppointmentStatus? _lastStatusFilter;
  int? _lastCustomerId;

  List<Appointment> get appointments => _appointments;
  List<Appointment> get upcomingAppointments => _upcomingAppointments;

  Future<void> loadAppointments({
    DateTime? date,
    String? startDate,
    String? endDate,
    int? customerId,
    AppointmentStatus? status,
  }) {
    _lastDateFilter = date;
    _lastStartDate = startDate;
    _lastEndDate = endDate;
    _lastCustomerId = customerId;
    _lastStatusFilter = status;
    return load('appointments', () async {
      _appointments = await _appointmentDao.getAll(
        date: date,
        startDate: startDate,
        endDate: endDate,
        customerId: customerId,
        status: status,
      );
    });
  }

  Future<Appointment?> getAppointment(int id) => _appointmentDao.get(id);

  Future<List<Appointment>> getForCustomer(int customerId) =>
      _appointmentDao.getForCustomer(customerId);

  /// Adds [appointments], each with [services]. Several become a series.
  Future<List<int>> addAppointments(List<Appointment> appointments,
      {List<AppointmentService> services = const []}) async {
    final ids = await _appointmentDao.insertAll(appointments, services: services);
    for (final (i, id) in ids.indexed) {
      await _notifications.scheduleAppointmentReminder(appointments[i].copyWith(id: id));
    }
    await _reloadCurrentLists();
    return ids;
  }

  Future<void> updateAppointments(List<Appointment> appointments,
      {List<AppointmentService>? services}) async {
    await _appointmentDao.updateAll(appointments, services: services);
    for (final appointment in appointments) {
      final refreshed = await _appointmentDao.get(appointment.id!);
      if (refreshed == null) continue;
      if (refreshed.status == AppointmentStatus.pending) {
        await _notifications.scheduleAppointmentReminder(refreshed);
      } else {
        await _notifications.cancelReminder(refreshed.id!);
      }
    }
    await _reloadCurrentLists();
  }

  /// Shows changes made elsewhere, such as an advance.
  Future<void> reload() => _reloadCurrentLists();

  Future<Map<int, int>> getMissedCounts() => _appointmentDao.getMissedCounts();

  Future<List<Appointment>> getLaterInSeries(Appointment appointment) =>
      _appointmentDao.getLaterInSeries(appointment);

  /// Sets the reminders still to come again, in case the phone lost them. One
  /// that is already showing is left alone.
  Future<void> restoreReminders({DateTime? now}) async {
    final at = now ?? DateTime.now();
    final booked = await _appointmentDao.getAll(
      startDate: at.toIso8601String().substring(0, 10),
      status: AppointmentStatus.pending,
    );
    for (final a in booked) {
      final minutes = a.reminderMinutesBefore;
      if (minutes == null) continue;
      final remindAt = DateTime.parse('${a.appointmentDate}T${a.startTime}')
          .subtract(Duration(minutes: minutes));
      if (remindAt.isAfter(at)) await _notifications.scheduleAppointmentReminder(a);
    }
  }

  /// Replaces every scheduled notification with one for each pending
  /// appointment from today on. Needed after a restore, because notifications
  /// are held by the phone and still belong to the replaced data.
  Future<void> rescheduleAllReminders() async {
    await _notifications.cancelAll();
    final now = DateTime.now();
    final pending = await _appointmentDao.getAll(
      startDate: DateTime(now.year, now.month, now.day)
          .toIso8601String()
          .substring(0, 10),
      status: AppointmentStatus.pending,
    );
    for (final appointment in pending) {
      await _notifications.scheduleAppointmentReminder(appointment);
    }
  }

  Future<void> cancelAppointments(List<int> ids) async {
    await _appointmentDao.cancelAll(ids);
    for (final id in ids) {
      await _notifications.cancelReminder(id);
    }
    await _reloadCurrentLists();
  }

  Future<void> markNotAttended(int id) async {
    await _appointmentDao.updateStatus(id, AppointmentStatus.notAttended);
    await _notifications.cancelReminder(id);
    await _reloadCurrentLists();
  }

  /// Takes back [markNotAttended].
  Future<void> undoNotAttended(int id) async {
    await _appointmentDao.updateStatus(id, AppointmentStatus.pending);
    await onReopened(id);
  }

  /// Builds the (unsaved) visit + visit-service prefill for "Mark Completed".
  /// The caller (New Visit screen) shows this to the user for review/edits;
  /// nothing is written to the database until the visit is actually saved.
  Future<Visit> buildPrefillVisit(Appointment appointment) async {
    final visitDate = _appointmentDateTime(appointment).toIso8601String();
    return Visit(
      customerId: appointment.customerId,
      visitDate: visitDate,
      subtotal: 0,
      discountType: DiscountType.fixed,
      discountValue: 0,
      discountAmount: 0,
      finalTotal: 0,
      totalPaid: 0,
      pendingAmount: 0,
      paymentStatus: PaymentStatus.pending,
      notes: appointment.notes,
      createdDate: DateTime.now().toIso8601String(),
      customerName: appointment.customerName,
      customerPhone: appointment.customerPhone,
      packageId: appointment.packageId,
      packageNameSnapshot: appointment.packageNameSnapshot,
      packageNormalTotal: appointment.packageNormalTotal,
      packagePrice: appointment.packagePrice,
      packageDiscount: appointment.packageDiscount,
    );
  }

  Future<List<VisitService>> buildPrefillServices(Appointment appointment) async {
    if (appointment.services.isNotEmpty) {
      return appointment.services
          .map((s) => VisitService(
                visitId: 0,
                serviceId: s.serviceId,
                categoryId: s.categoryId,
                serviceTypeId: s.serviceTypeId,
                categoryNameSnapshot: s.categoryNameSnapshot,
                serviceTypeNameSnapshot: s.serviceTypeNameSnapshot,
                serviceNameSnapshot: s.serviceNameSnapshot,
                price: s.price,
                quantity: s.quantity,
                total: s.total,
                createdAt: DateTime.now().toIso8601String(),
                isPackageItem: s.isPackageItem,
                packageId: s.packageId,
                normalPriceSnapshot: s.normalPriceSnapshot,
                staffId: s.staffId,
                staffName: s.staffName,
              ))
          .toList();
    }

    // Legacy fallback for appointments created before multi-service support.
    if (appointment.serviceId == null &&
        appointment.serviceNameSnapshot.isEmpty) {
      return const [];
    }
    final service = appointment.serviceId != null
        ? await _serviceDao.get(appointment.serviceId!)
        : null;
    final category = appointment.categoryId != null
        ? await _categoryDao.get(appointment.categoryId!)
        : null;
    final serviceType = appointment.serviceTypeId != null
        ? await _serviceTypeDao.get(appointment.serviceTypeId!)
        : null;
    final categoryName = service?.categoryName ?? category?.name ?? '';
    final serviceTypeName = service?.serviceTypeName ?? serviceType?.name;
    final price = service?.defaultPrice ?? 0.0;
    return [
      VisitService(
        visitId: 0,
        serviceId: appointment.serviceId,
        categoryId: appointment.categoryId,
        serviceTypeId: appointment.serviceTypeId,
        categoryNameSnapshot: categoryName,
        serviceTypeNameSnapshot: serviceTypeName,
        serviceNameSnapshot: appointment.serviceNameSnapshot,
        price: price,
        total: price,
        createdAt: DateTime.now().toIso8601String(),
      ),
    ];
  }

  /// Call after an appointment was completed by saving its visit (see
  /// `VisitDao.insertVisit`): cancels its reminder and reloads the lists.
  Future<void> onCompletedWithVisit(int appointmentId) async {
    await _notifications.cancelReminder(appointmentId);
    await _reloadCurrentLists();
  }

  /// Call after cancelling a visit made its appointment pending again.
  Future<void> onReopened(int appointmentId) async {
    final appointment = await getAppointment(appointmentId);
    if (appointment != null) {
      await _notifications.scheduleAppointmentReminder(appointment);
    }
    await _reloadCurrentLists();
  }

  Future<void> deleteAppointments(List<int> ids) async {
    await _appointmentDao.deleteAll(ids);
    for (final id in ids) {
      await _notifications.cancelReminder(id);
    }
    await _reloadCurrentLists();
  }

  Future<void> loadUpcomingAppointments() =>
      load('upcoming appointments', () async {
        _upcomingAppointments = await _appointmentDao.getUpcoming();
      });

  Future<List<Appointment>> getOverlapping(List<Appointment> appointments) =>
      _appointmentDao.getOverlapping(appointments);

  Future<Map<String, dynamic>> getAppointmentStats(DateRange range) {
    return _reportDao.getAppointmentStats(
      range.start.toIso8601String(),
      range.endExclusive.toIso8601String(),
    );
  }

  Future<void> _reloadCurrentLists() async {
    await loadAppointments(
      date: _lastDateFilter,
      startDate: _lastStartDate,
      endDate: _lastEndDate,
      customerId: _lastCustomerId,
      status: _lastStatusFilter,
    );
    await loadUpcomingAppointments();
  }

  DateTime _appointmentDateTime(Appointment appointment) {
    final date = DateTime.parse(appointment.appointmentDate);
    final parts = appointment.startTime.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }
}
