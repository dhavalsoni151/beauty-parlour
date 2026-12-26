import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/models/appointment_models.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/package_models.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/providers/package_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/load_and_save.dart';
import 'bill_draft.dart';
import 'new_visit/customer_step.dart';
import 'new_visit/payment_step.dart';
import 'new_visit/services_step.dart';
import 'new_visit/visit_saved_dialog.dart';

/// Makes a bill in three steps, or edits a saved one. The rules for its amounts
/// are in [BillDraft].
class NewVisitScreen extends StatefulWidget {
  final int? preselectedCustomerId;

  /// Set when completing an appointment, so the visit is linked to it.
  final int? fromAppointmentId;
  final int? editVisitId;

  /// Fills the bill from the customer's last visit.
  final bool repeatLastVisit;
  const NewVisitScreen({
    super.key,
    this.preselectedCustomerId,
    this.fromAppointmentId,
    this.editVisitId,
    this.repeatLastVisit = false,
  });

  @override
  State<NewVisitScreen> createState() => _NewVisitScreenState();
}

class _NewVisitScreenState extends State<NewVisitScreen> with LoadsData {
  int _step = 0; // 0 = customer, 1 = services, 2 = payment
  BillDraft _bill = BillDraft();
  Customer? _customer;

  /// The customer's last visit, which a new bill can repeat.
  Visit? _lastVisit;
  Appointment? _appointment;
  DateTime _visitDate = DateTime.now();
  PaymentMethod _method = PaymentMethod.cash;
  bool _isSaving = false;
  bool _isSaved = false;

  bool get _isEditing => widget.editVisitId != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) loadData(_load);
    });
  }

  Future<void> _load() async {
    final categories = context.read<CategoryProvider>();
    final services = context.read<ServiceProvider>();
    final customers = context.read<CustomerProvider>();
    final visits = context.read<VisitProvider>();
    final appointments = context.read<AppointmentProvider>();
    await categories.loadCategories();
    await services.loadServices();
    await customers.loadCustomers();
    categories.throwIfLoadFailed();
    services.throwIfLoadFailed();
    customers.throwIfLoadFailed();

    if (widget.editVisitId != null) {
      final visit = await visits.getVisit(widget.editVisitId!);
      if (visit == null) throw StateError('Visit not found');
      _customer = await customers.getCustomer(visit.customerId);
      _visitDate = DateTime.tryParse(visit.visitDate) ?? DateTime.now();
      _bill = BillDraft.edit(visit);
      _step = _customer != null ? 1 : 0;
    } else if (widget.fromAppointmentId != null) {
      final appointment = await appointments.getAppointment(widget.fromAppointmentId!);
      if (appointment == null) throw StateError('Appointment not found');
      _appointment = appointment;
      _customer = await customers.getCustomer(appointment.customerId);
      _visitDate = DateTime.tryParse(appointment.appointmentDate) ?? DateTime.now();
      _bill = BillDraft.fromAppointment(
        appointment,
        await appointments.buildPrefillServices(appointment),
      );
      _step = _customer != null ? 1 : 0;
    } else if (widget.preselectedCustomerId != null) {
      _customer = await customers.getCustomer(widget.preselectedCustomerId!);
      if (_customer != null) {
        _step = 1;
        await _findLastVisit(_customer!);
        if (mounted && widget.repeatLastVisit) _repeatLastVisit();
      }
    }
  }

  Future<void> _findLastVisit(Customer customer) async {
    Visit? last;
    try {
      last = await context.read<VisitProvider>().getLastVisit(customer.id!);
    } catch (e) {
      debugPrint('Finding the last visit failed: $e'); // the shortcut is left out
    }
    if (mounted && _customer?.id == customer.id) setState(() => _lastVisit = last);
  }

  void _repeatLastVisit() {
    final last = _lastVisit;
    if (last == null) return;
    final categories = context.read<CategoryProvider>().activeCategories.map((c) => c.id).toSet();
    final offered = context
        .read<ServiceProvider>()
        .allServices
        .where((s) => s.isActive && categories.contains(s.categoryId))
        .toList();
    final missing = _bill.repeat(last, offered);
    setState(() {});
    if (missing.isNotEmpty) {
      _showMessage('Left out because no longer offered: ${missing.join(', ')}');
    }
  }

  void _showMessage(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _save() async {
    // Repeated taps, or coming back after saving, must not add a second visit.
    if (_isSaving || _isSaved) return;
    final now = DateTime.now();
    if (!_isEditing && DateUtils.dateOnly(_visitDate).isAfter(DateUtils.dateOnly(now))) {
      _showMessage('Visit date cannot be in the future');
      return;
    }
    setState(() => _isSaving = true);
    try {
      final visits = context.read<VisitProvider>();
      final packages = context.read<PackageProvider>();
      final visitDate =
          _bill.editing?.visitDate ??
          DateTime(
            _visitDate.year,
            _visitDate.month,
            _visitDate.day,
            now.hour,
            now.minute,
            now.second,
          ).toIso8601String();
      final createdDate = _bill.editing?.createdDate ?? now.toIso8601String();

      // The visit date or the package may have changed since it was chosen. An
      // existing bill keeps the package as it was when it was saved.
      Package? package = _bill.package;
      if (package != null && !_isEditing) {
        final validation = await packages.validate(package.id!, visitDate);
        package = validation.isValid ? validation.package : null;
        if (package == null) {
          if (!mounted) return;
          setState(() => _isSaving = false);
          _showMessage(
            validation.message ?? 'This package is no longer valid for the selected date.',
          );
          return;
        }
      }

      final visit = _bill.toVisit(
        customerId: _customer!.id!,
        visitDate: visitDate,
        createdDate: createdDate,
        validPackage: package,
      );
      final services = [for (final line in _bill.lines) line.toVisitService(createdDate)];
      int visitId;
      if (_isEditing) {
        visitId = visit.id!;
        await visits.updateVisit(visit, services);
      } else {
        visitId = await visits.saveVisit(visit, services, [
          if (visit.totalPaid > 0)
            Payment(
              visitId: 0,
              paymentDate: visitDate,
              amount: visit.totalPaid,
              paymentMethod: _method,
            ),
        ], appointmentId: _appointment?.id);
      }
      // The visit is saved from here on. A failed refresh must not be reported
      // as a failed save, or the user would enter the visit again.
      _isSaved = true;
      if (!mounted) return;
      await _refreshOtherScreens();
      if (!mounted) return;
      setState(() => _isSaving = false);
      if (_isEditing) {
        context.pop(true);
      } else {
        showVisitSavedDialog(context, visitId, visit..services = services, _customer!);
      }
    } catch (e) {
      if (e is! UserMessageException) debugPrint('Saving a visit failed: $e');
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage(
        e is UserMessageException ? e.message : 'The visit could not be saved. Please try again.',
      );
    }
  }

  Future<void> _refreshOtherScreens() async {
    final appointments = context.read<AppointmentProvider>();
    final dashboard = context.read<DashboardProvider>();
    try {
      if (_appointment != null) await appointments.onCompletedWithVisit(_appointment!.id!);
      await dashboard.loadDashboard();
    } catch (e) {
      debugPrint('Refreshing after saving a visit failed: $e');
    }
  }

  // After a bill is saved there is nothing left to do on this screen, so leaving
  // it always lands on the customer list instead of the (already saved) bill form.
  void _leaveToCustomers() => context.go('/customers');

  void _close() {
    if (_isEditing) {
      context.pop(_isSaved);
    } else if (_isSaved) {
      _leaveToCustomers();
    } else {
      context.pop();
    }
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final customer = _customer;
    return PopScope(
      canPop: !_isSaved || _isEditing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isEditing) _leaveToCustomers();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit Visit' : 'New Visit'),
          leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: _close),
          actions: [
            if (_step > 0 && !_isSaved)
              TextButton(
                onPressed: () => setState(() => _step = _step - 1),
                child: const Text('Back'),
              ),
          ],
        ),
        body: whenLoaded(
          () => IndexedStack(
            index: _step,
            children: [
              CustomerStep(
                onSelected: (chosen) {
                  setState(() {
                    _customer = chosen;
                    _lastVisit = null;
                    _step = 1;
                  });
                  if (!_isEditing && _appointment == null) _findLastVisit(chosen);
                },
              ),
              if (customer != null) ...[
                ServicesStep(
                  bill: _bill,
                  customer: customer,
                  visitDate: _visitDate,
                  onChanged: _rebuild,
                  onRepeatLastVisit: _lastVisit == null ? null : _repeatLastVisit,
                  onChangeCustomer: () => setState(() {
                    _step = 0;
                    _customer = null;
                  }),
                  onProceed: () => setState(() => _step = 2),
                ),
                PaymentStep(
                  bill: _bill,
                  customer: customer,
                  visitDate: _visitDate,
                  method: _method,
                  isSaving: _isSaving,
                  isSaved: _isSaved,
                  onChanged: _rebuild,
                  onDateChanged: (date) => setState(() => _visitDate = date),
                  onMethodChanged: (method) => setState(() => _method = method),
                  onSave: _save,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
