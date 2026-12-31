import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/appointment_models.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/package_models.dart';
import '../../core/models/prepaid.dart';
import '../../core/models/product.dart';
import '../../core/models/staff.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/providers/package_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import 'bill_draft.dart';
import 'new_visit/customer_step.dart';
import 'new_visit/payment_step.dart';
import 'new_visit/services_step.dart';
import 'new_visit/visit_saved_dialog.dart';
import 'unfinished_bill.dart';

/// Makes a bill in three steps, or edits a saved one. The rules for its amounts
/// are in [BillDraft].
class NewVisitScreen extends StatefulWidget {
  final int? preselectedCustomerId;

  /// Set when completing an appointment, so the visit is linked to it.
  final int? fromAppointmentId;
  final int? editVisitId;

  /// Fills the bill from the customer's last visit.
  final bool repeatLastVisit;

  /// Continues the unfinished bill without asking.
  final bool continueUnfinished;
  const NewVisitScreen({
    super.key,
    this.preselectedCustomerId,
    this.fromAppointmentId,
    this.editVisitId,
    this.repeatLastVisit = false,
    this.continueUnfinished = false,
  });

  @override
  State<NewVisitScreen> createState() => _NewVisitScreenState();
}

class _NewVisitScreenState extends State<NewVisitScreen> with LoadsData {
  int _step = 0; // 0 = customer, 1 = services, 2 = payment

  /// Where Back leaves this screen: a bill opened for a customer starts at its
  /// services.
  int _firstStep = 0;
  BillDraft _bill = BillDraft();
  Customer? _customer;

  /// The customer's last visit, which a new bill can repeat.
  Visit? _lastVisit;
  Appointment? _appointment;
  List<int> _recentCustomerIds = const [];
  List<Product> _products = const [];
  List<Staff> _staff = const [];
  DateTime _visitDate = DateTime.now();
  bool _isSaving = false;
  bool _isSaved = false;

  /// Whether the user changed the bill since it was opened.
  bool _isChanged = false;

  bool get _isEditing => widget.editVisitId != null;

  /// Whether leaving now would lose something.
  bool get _hasUnsaved =>
      _isChanged && !_isSaved && (_isEditing || !_bill.isEmpty);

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
    final method = context.read<SettingsProvider>().defaultPaymentMethod;
    await categories.loadCategories();
    await services.loadServices();
    await customers.loadCustomers();
    categories.throwIfLoadFailed();
    services.throwIfLoadFailed();
    customers.throwIfLoadFailed();
    _products = await ProductDao().getAll();
    _staff = await StaffDao().getAll();

    if (!_isEditing) {
      _recentCustomerIds = await visits.getRecentCustomerIds();
      if (await _continueUnfinished()) return;
    }

    if (widget.editVisitId != null) {
      final visit = await visits.getVisit(widget.editVisitId!);
      if (visit == null) throw StateError('Visit not found');
      _customer = await customers.getCustomer(visit.customerId);
      _visitDate = DateTime.tryParse(visit.visitDate) ?? DateTime.now();
      _bill = BillDraft.edit(visit)
        ..customPrices = await CustomPriceDao().getPricesFor(visit.customerId);
      _step = _customer != null ? 1 : 0;
    } else if (widget.fromAppointmentId != null) {
      final appointment = await appointments.getAppointment(
        widget.fromAppointmentId!,
      );
      if (appointment == null) throw StateError('Appointment not found');
      _appointment = appointment;
      _customer = await customers.getCustomer(appointment.customerId);
      _visitDate =
          DateTime.tryParse(appointment.appointmentDate) ?? DateTime.now();
      _bill = BillDraft.fromAppointment(
        appointment,
        await appointments.buildPrefillServices(appointment),
      );
      if (_customer != null) {
        final prices = await CustomPriceDao().getPricesFor(_customer!.id!);
        // The price of an event was agreed, even where it is the normal one.
        appointment.bookingId == null
            ? _bill.useCustomPrices(prices)
            : _bill.customPrices = prices;
      }
      _bill.arePricesAgreed = appointment.bookingId != null;
      _step = _customer != null ? 1 : 0;
    } else if (widget.preselectedCustomerId != null) {
      _customer = await customers.getCustomer(widget.preselectedCustomerId!);
      if (_customer != null) {
        _step = 1;
        _bill.useCustomPrices(
          await CustomPriceDao().getPricesFor(_customer!.id!),
        );
        await _findLastVisit(_customer!);
        if (mounted && widget.repeatLastVisit) await _repeatLastVisit();
      }
    }
    if (!_isEditing) {
      _bill.payments.first.method = method;
      await _offerPrepaid(useAdvance: true);
    }
    _firstStep = _step;
  }

  /// Offers the bill that was being made when the app closed. Returns true if it
  /// is on the screen now.
  Future<bool> _continueUnfinished() async {
    final found = await UnfinishedBill.load();
    if (found == null || !mounted) return false;
    final customer = await context.read<CustomerProvider>().getCustomer(
      found.customerId,
    );
    if (!mounted) return false;
    if (customer == null ||
        !(widget.continueUnfinished || await _askToContinue(found.summary))) {
      await UnfinishedBill.clear();
      return false;
    }
    final prices = await CustomPriceDao().getPricesFor(customer.id!);
    if (!mounted) return false;
    // The price stays as it was typed, but the service must still exist.
    final existing = {
      for (final s in context.read<ServiceProvider>().allServices) s.id,
    };
    final missing = [
      for (final line in found.bill.lines)
        if (!existing.contains(line.service.id)) line,
    ];
    missing.forEach(found.bill.remove);
    _bill = found.bill..customPrices = prices;
    _customer = customer;
    _visitDate = found.visitDate;
    _step = found.step.clamp(1, _bill.isEmpty ? 1 : 2);
    _isChanged = true;
    if (found.appointmentId != null) {
      final booked = await context.read<AppointmentProvider>().getAppointment(
        found.appointmentId!,
      );
      if (booked?.status == AppointmentStatus.pending) _appointment = booked;
      _bill.arePricesAgreed = booked?.bookingId != null;
    }
    await _offerPrepaid();
    if (missing.isNotEmpty && mounted) {
      _showMessage(
        tr('Left out because no longer offered: {missing}', {
          'missing': missing.map((l) => l.service.name).join(', '),
        }),
      );
    }
    return true;
  }

  Future<bool> _askToContinue(String summary) async {
    final wanted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(tr('Unfinished Bill')),
          content: Text(
            tr('This bill was not saved: {summary}.', {'summary': summary}),
            style: ctx.text.body,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Discard It')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Continue Bill')),
            ),
          ],
        ),
      ),
    );
    // Closed with the screen rather than by a choice: keep the bill.
    return wanted ?? true;
  }

  /// Called after every change. A new bill is kept in case the app closes.
  void _onChanged() {
    setState(() {
      _isChanged = true;
      _bill.visitDate = _visitDate;
      _bill.limitPayments();
    });
    _keep();
  }

  Future<void> _keep() async {
    if (_isEditing || _isSaving || _isSaved || !_isChanged) return;
    final customer = _customer;
    try {
      if (_bill.isEmpty) {
        await UnfinishedBill.clear();
      } else if (customer != null) {
        await UnfinishedBill(
          customerId: customer.id!,
          customerName: customer.name,
          step: _step,
          visitDate: _visitDate,
          appointmentId: _appointment?.id,
          bill: _bill,
        ).store();
      }
    } catch (e) {
      debugPrint('Keeping the unfinished bill failed: $e'); // billing goes on
    }
  }

  void _goTo(int step) {
    setState(() => _step = step);
    _keep();
  }

  Future<void> _findLastVisit(Customer customer) async {
    Visit? last;
    try {
      last = await context.read<VisitProvider>().getLastVisit(customer.id!);
    } catch (e) {
      debugPrint(
        'Finding the last visit failed: $e',
      ); // the shortcut is left out
    }
    if (mounted && _customer?.id == customer.id)
      setState(() => _lastVisit = last);
  }

  /// Finds what the customer paid earlier, so the bill can use it.
  Future<void> _offerPrepaid({bool useAdvance = false}) async {
    final customer = _customer;
    if (customer == null) return;
    final percent = context.read<SettingsProvider>().loyaltyPercent;
    var reward = 0.0;
    var usable = const <Prepaid>[];
    try {
      if (percent != null) reward = await RewardDao().getBalance(customer.id!);
      usable = [
        ...await PrepaidDao().getOpenPackages(customerId: customer.id),
        ...await PrepaidDao().getUsable(
          customer.id!,
          appointmentId: _appointment?.id,
          vouchers: _bill.voucherIds,
        ),
      ];
    } catch (e) {
      debugPrint(
        'Finding prepaid money failed: $e',
      ); // the bill works without it
    }
    if (!mounted || _customer?.id != customer.id) return;
    setState(() {
      _bill.visitDate = _visitDate;
      _bill.rewardPercent = percent;
      _bill.rewardBalance = reward < 0 ? 0 : reward;
      _bill.offer(
        usable,
        useAdvance: useAdvance,
        useSessions: _appointment?.bookingId == null,
      );
    });
  }

  Future<void> _repeatLastVisit() async {
    final last = _lastVisit;
    if (last == null) return;
    final categories = context
        .read<CategoryProvider>()
        .activeCategories
        .map((c) => c.id)
        .toSet();
    final offered = context
        .read<ServiceProvider>()
        .allServices
        .where((s) => s.isActive && categories.contains(s.categoryId))
        .toList();
    final missing = _bill.repeat(last, offered);
    // Opened from the profile to repeat it: nothing was entered here yet.
    isLoading ? setState(() {}) : _onChanged();
    if (missing.isNotEmpty) {
      _showMessage(
        tr('Left out because no longer offered: {missing}', {
          'missing': missing.join(', '),
        }),
      );
    }
  }

  void _showMessage(String message) => showMessage(context, message);

  Future<void> _save() async {
    // Repeated taps, or coming back after saving, must not add a second visit.
    if (_isSaving || _isSaved) return;
    final now = DateTime.now();
    if (!_isEditing &&
        DateUtils.dateOnly(_visitDate).isAfter(DateUtils.dateOnly(now))) {
      _showMessage(tr('Visit date cannot be in the future'));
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
            validation.message ??
                tr('This package is no longer valid for the selected date.'),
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
      final services = [
        for (final line in _bill.lines) line.toVisitService(createdDate),
      ];
      final prices = {
        if (_bill.keepPrices)
          for (final line in _bill.typedPrices)
            line.service.id!: line.price.round(),
      };
      int visitId;
      if (_isEditing) {
        visitId = visit.id!;
        await visits.updateVisit(visit, services);
      } else {
        visitId = await visits.saveVisit(
          visit,
          services,
          _bill.toPayments(visitDate),
          appointmentId: _appointment?.id,
          extra: _bill.extraToSave,
        );
      }
      // The visit is saved from here on. A failed refresh must not be reported
      // as a failed save, or the user would enter the visit again.
      _isSaved = true;
      feelSaved();
      UnfinishedBill.current.value = null; // the DAO cleared it
      await _keepPrices(prices);
      if (!mounted) return;
      await _refreshOtherScreens();
      if (!mounted) return;
      setState(() => _isSaving = false);
      if (_isEditing) {
        context.pop(true);
      } else {
        showVisitSavedDialog(
          context,
          visitId,
          visit..services = services,
          _customer!,
        );
      }
    } catch (e) {
      if (e is! UserMessageException) debugPrint('Saving a visit failed: $e');
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage(
        e is UserMessageException
            ? e.message
            : tr('The bill could not be saved. Please try again.'),
      );
    }
  }

  /// Saves [prices], by service, as the customer's own. The bill is already
  /// saved, so a failure is only told.
  Future<void> _keepPrices(Map<int, int> prices) async {
    try {
      for (final MapEntry(key: service, value: price) in prices.entries) {
        await CustomPriceDao().saveCustomerPrice(
          customerId: _customer!.id!,
          serviceId: service,
          customPrice: price,
        );
      }
    } catch (e) {
      debugPrint('Keeping the prices failed: $e');
      if (mounted) {
        _showMessage(tr('The bill was saved, but not the prices for later.'));
      }
    }
  }

  Future<void> _refreshOtherScreens() async {
    final appointments = context.read<AppointmentProvider>();
    final dashboard = context.read<DashboardProvider>();
    try {
      if (_appointment != null)
        await appointments.onCompletedWithVisit(_appointment!.id!);
      await dashboard.loadDashboard();
    } catch (e) {
      debugPrint('Refreshing after saving a visit failed: $e');
    }
  }

  // After a bill is saved there is nothing left to do on this screen, so leaving
  // it always lands on the customer list instead of the (already saved) bill form.
  void _leaveToCustomers() => context.go('/customers');

  /// Back, in the app bar and on the phone: the step before, then out.
  Future<void> _back() async {
    if (_isSaving) return;
    if (_isSaved && !_isEditing) return _leaveToCustomers();
    if (_step > _firstStep && !_isSaved) return _goTo(_step - 1);
    if (_hasUnsaved) {
      final discard = await ConfirmDialog.show(
        context,
        title: _isEditing ? tr('Discard Changes?') : tr('Discard This Bill?'),
        message: _isEditing
            ? tr('The bill stays as it was before.')
            : tr(
                '{customer}: {servicesLabel}, '
                '{total}. It has not been saved.',
                {
                  'customer': _customer?.name ?? tr('It'),
                  'servicesLabel': _bill.servicesLabel,
                  'total': AppFormatters.formatCurrency(_bill.total),
                },
              ),
        confirmLabel: tr('Discard'),
        confirmColor: context.colors.error,
      );
      if (!discard || !mounted) return;
      if (!_isEditing) {
        // Leaving must work even if this fails; the bill is then offered again.
        await UnfinishedBill.clear().catchError((Object e) => debugPrint('$e'));
        if (!mounted) return;
      }
    }
    _isEditing ? context.pop(_isSaved) : context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final customer = _customer;
    return PopScope(
      canPop:
          isLoading ||
          loadFailed ||
          (_step <= _firstStep &&
              !_hasUnsaved &&
              !_isSaving &&
              (!_isSaved || _isEditing)),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(
          title: Text([tr('New Visit'), tr('Services'), tr('Payment')][_step]),
          leading: BackButton(onPressed: isReady ? _back : null),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.l),
              child: Text(
                _isEditing
                    ? tr('Bill #{editVisitId}', {
                        'editVisitId': widget.editVisitId,
                      })
                    : tr('Step {step} of 3', {'step': _step + 1}),
                style: context.text.body,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.3),
              ),
            ),
          ],
          bottom: _isEditing ? null : _Progress(_step),
        ),
        bottomNavigationBar: !isReady || customer == null
            ? null
            : switch (_step) {
                1 => ServicesBar(bill: _bill, onProceed: () => _goTo(2)),
                2 => PaymentBar(
                  bill: _bill,
                  isSaving: _isSaving,
                  isSaved: _isSaved,
                  onSave: _save,
                ),
                _ => null,
              },
        body: whenLoaded(
          () => IndexedStack(
            index: _step,
            children: [
              CustomerStep(
                recentIds: _recentCustomerIds,
                onSelected: (chosen) async {
                  var prices = const <int, int>{};
                  final loaded = await trySave(
                    context,
                    () async => prices = await CustomPriceDao().getPricesFor(
                      chosen.id!,
                    ),
                    failure: tr('Could not load.'),
                  );
                  if (!loaded || !mounted) return;
                  setState(() {
                    _isEditing
                        ? _bill.customPrices = prices
                        : _bill.useCustomPrices(prices);
                    _customer = chosen;
                    _bill.offer(const []);
                    if (!_isEditing) _bill.useReward = false;
                    _lastVisit = null;
                    _step = 1;
                  });
                  _keep();
                  if (!_isEditing) _offerPrepaid(useAdvance: true);
                  if (!_isEditing && _appointment == null)
                    _findLastVisit(chosen);
                },
              ),
              if (customer != null) ...[
                ServicesStep(
                  bill: _bill,
                  customer: customer,
                  lastVisitDate: DateTime.tryParse(_lastVisit?.visitDate ?? ''),
                  visitDate: _visitDate,
                  products: _products,
                  onChanged: _onChanged,
                  onRepeatLastVisit: _lastVisit?.services.isEmpty ?? true
                      ? null
                      : _repeatLastVisit,
                  onChangeCustomer: () => setState(() {
                    _step = _firstStep = 0;
                    _customer = null;
                  }),
                ),
                PaymentStep(
                  bill: _bill,
                  customer: customer,
                  visitDate: _visitDate,
                  isSaved: _isSaved,
                  staff: _staff,
                  onChanged: _onChanged,
                  onDateChanged: (date) {
                    _visitDate = date;
                    _onChanged();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// How far along the bill is, under the title.
class _Progress extends StatelessWidget implements PreferredSizeWidget {
  final int step;
  const _Progress(this.step);

  @override
  Size get preferredSize => const Size.fromHeight(12);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.s),
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: AppSpace.xs),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 4,
                decoration: BoxDecoration(
                  color: i <= step
                      ? context.brandColor
                      : context.colors.divider,
                  borderRadius: BorderRadius.circular(AppRadius.small),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
