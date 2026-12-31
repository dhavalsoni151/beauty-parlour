import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/appointment_models.dart';
import '../../core/models/booking.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/package_models.dart';
import '../../core/models/staff.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/package_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../packages/package_picker_sheet.dart';
import 'appointment_dialogs.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/customer_dialogs.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/service_picker.dart';
import '../../shared/widgets/design.dart';
import '../staff/staff_choice.dart';

class AppointmentFormScreen extends StatefulWidget {
  final int? appointmentId;

  /// When set (e.g. from the Customer Reminders "Book Appointment" action),
  /// the form opens with this customer already selected.
  final int? preselectedCustomerId;

  /// When set, the customer and services come from this waiting list entry.
  final int? waitingId;

  /// Adds the appointment as an event of this bridal booking.
  final int? bookingId;

  /// The day and time a new appointment starts with, when booked from the
  /// calendar.
  final DateTime? initialDate;
  final TimeOfDay? initialTime;

  const AppointmentFormScreen({
    super.key,
    this.appointmentId,
    this.preselectedCustomerId,
    this.waitingId,
    this.bookingId,
    this.initialDate,
    this.initialTime,
  });

  @override
  State<AppointmentFormScreen> createState() => _AppointmentFormScreenState();
}

class _AppointmentFormScreenState extends State<AppointmentFormScreen>
    with LoadsData {
  final _notesController = TextEditingController();

  /// Only for an event of a bridal booking. Its agreed price is shared between
  /// its services, and is their usual price until one is typed.
  Booking? _booking;
  final _eventName = TextEditingController();
  final _agreed = TextEditingController();
  bool _hasOwnPrice = false;
  static List<String> get _eventNames => [
    tr('Trial'),
    tr('Mehendi'),
    tr('Haldi'),
    tr('Sangeet'),
    tr('Wedding'),
    tr('Reception'),
  ];

  final _serviceDao = ServiceDao();

  List<Customer> _customers = [];

  Customer? _selectedCustomer;
  final List<_AppointmentServiceEntry> _selectedServices = [];

  /// The customer's special prices, by service.
  Map<int, int> _customPrices = const {};

  /// The package currently applied to this appointment (its services are
  /// mirrored into [_selectedServices] with `packageId` set). Only one
  /// package can be active per appointment; additional individual services
  /// can still be added alongside it.
  Package? _selectedPackage;
  DateTime _appointmentDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  TimeOfDay _startTime = TimeOfDay.fromDateTime(
    DateTime.now().add(const Duration(minutes: 30)),
  );
  int? _reminderMinutesBefore = 30;

  /// Weeks between repeats of a new appointment, or null to book it once.
  int? _repeatWeeks;
  int _repeatCount = 4;

  /// Minutes taken by each service that has a duration, by service id.
  Map<int, int> _durations = {};

  /// Appointments missed, by customer id.
  Map<int, int> _missed = {};
  List<Staff> _staff = const [];
  bool _isSaving = false;
  Appointment? _existingAppointment;

  @override
  void initState() {
    super.initState();
    _appointmentDate = widget.initialDate ?? _appointmentDate;
    _startTime = widget.initialTime ?? _startTime;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) loadData(_loadInitialData);
    });
  }

  @override
  void dispose() {
    _notesController.dispose();
    _eventName.dispose();
    _agreed.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final customerProvider = context.read<CustomerProvider>();
    final categoryProvider = context.read<CategoryProvider>();
    final serviceProvider = context.read<ServiceProvider>();
    final appointments = context.read<AppointmentProvider>();
    await customerProvider.loadCustomers();
    await categoryProvider.loadCategories();
    await serviceProvider.loadServices();
    customerProvider.throwIfLoadFailed();
    categoryProvider.throwIfLoadFailed();
    serviceProvider.throwIfLoadFailed();

    _durations = await _serviceDao.getDurations();
    _staff = await StaffDao().getAll();
    _missed = await appointments.getMissedCounts();
    _customers = List<Customer>.from(customerProvider.allCustomers);

    final waiting = widget.waitingId == null
        ? null
        : await WaitingListDao().get(widget.waitingId!);
    if (waiting != null) {
      _selectedServices.clear();
      for (final id in waiting.services.keys) {
        final service = await _serviceDao.get(id);
        if (service == null || !service.isActive) continue;
        _selectedServices.add(
          _AppointmentServiceEntry(
            serviceId: id,
            categoryId: service.categoryId,
            serviceTypeId: service.serviceTypeId,
            categoryName: service.categoryName ?? '',
            serviceTypeName: service.serviceTypeName,
            serviceName: service.name,
            price: service.defaultPrice,
          ),
        );
      }
      _notesController.text = waiting.notes;
    }

    // Preselect a customer when opened from a reminder or the waiting list.
    if (widget.bookingId != null) {
      _booking = await BookingDao().get(widget.bookingId!);
      if (_booking == null) throw StateError('Booking not found');
    }
    final preselected =
        _booking?.customerId ??
        waiting?.customerId ??
        widget.preselectedCustomerId;
    if (widget.appointmentId == null && preselected != null) {
      final pre = await customerProvider.getCustomer(preselected);
      if (pre != null) {
        if (!_customers.any((c) => c.id == pre.id)) {
          _customers = [..._customers, pre];
        }
        _selectedCustomer = pre;
      }
    }

    if (widget.appointmentId != null) {
      final appointment = await appointments.getAppointment(
        widget.appointmentId!,
      );
      // Without it, saving would add a second appointment.
      if (appointment == null) throw StateError('Appointment not found');
      if (mounted) {
        _existingAppointment = appointment;
        if (appointment.bookingId case final id?) {
          _booking = await BookingDao().get(id);
          _eventName.text = appointment.eventName ?? '';
          _hasOwnPrice = true;
        }
        _selectedCustomer = await customerProvider.getCustomer(
          appointment.customerId,
        );
        if (_selectedCustomer != null &&
            !_customers.any((c) => c.id == _selectedCustomer!.id)) {
          _customers = [..._customers, _selectedCustomer!];
        }

        _notesController.text = appointment.notes ?? '';
        _appointmentDate = DateTime.parse(appointment.appointmentDate);
        _startTime = _parseTimeOfDay(appointment.startTime);
        _reminderMinutesBefore = appointment.reminderMinutesBefore;
      }
    }

    if (_existingAppointment != null) {
      final services = _existingAppointment!.services.isNotEmpty
          ? _existingAppointment!.services
          : await _legacyServiceAsList(_existingAppointment!);
      _selectedServices.clear();
      for (final s in services) {
        _selectedServices.add(
          _AppointmentServiceEntry(
            serviceId: s.serviceId,
            categoryId: s.categoryId,
            serviceTypeId: s.serviceTypeId,
            categoryName: s.categoryNameSnapshot,
            serviceTypeName: s.serviceTypeNameSnapshot,
            serviceName: s.serviceNameSnapshot,
            price: s.price,
            usualPrice: serviceProvider.allServices
                .where((service) => service.id == s.serviceId)
                .firstOrNull
                ?.defaultPrice,
            quantity: s.quantity,
            staffId: s.staffId,
            packageId: s.isPackageItem ? s.packageId : null,
            normalPrice: s.isPackageItem
                ? (s.normalPriceSnapshot ?? s.price)
                : null,
          ),
        );
      }
      if (_existingAppointment!.hasPackage) {
        _selectedPackage = Package(
          id: _existingAppointment!.packageId,
          name: _existingAppointment!.packageNameSnapshot ?? tr('Package'),
          packagePrice: _existingAppointment!.packagePrice ?? 0,
          startDate: '',
          expiryDate: '',
          createdDate: _existingAppointment!.createdDate,
          services: _selectedServices
              .where((e) => e.packageId == _existingAppointment!.packageId)
              .map(
                (e) => PackageService(
                  packageId: _existingAppointment!.packageId!,
                  serviceId: e.serviceId,
                  categoryId: e.categoryId,
                  serviceTypeId: e.serviceTypeId,
                  categoryNameSnapshot: e.categoryName,
                  serviceTypeNameSnapshot: e.serviceTypeName,
                  serviceNameSnapshot: e.serviceName,
                  normalPrice: e.normalPrice ?? e.price,
                  packageServiceAmount: e.price,
                  quantity: e.quantity,
                ),
              )
              .toList(),
        );
      }
      if (_booking != null)
        _agreed.text = _selectedServicesTotal.toStringAsFixed(0);
    }
    if (mounted) await _loadCustomPrices();
  }

  /// Called after the services of an event changed.
  void _suggestPrice() {
    if (_booking == null || _hasOwnPrice) return;
    _agreed.text = _selectedServices
        .fold(0.0, (sum, s) => sum + s.usualPrice)
        .toStringAsFixed(0);
  }

  double get _agreedPrice => double.tryParse(_agreed.text) ?? 0;

  /// Converts a pre-multi-service appointment's legacy single-service columns
  /// into the same shape as [AppointmentService] so old data still displays.
  Future<List<AppointmentService>> _legacyServiceAsList(
    Appointment appointment,
  ) async {
    if (appointment.serviceId == null &&
        appointment.serviceNameSnapshot.isEmpty) {
      return const [];
    }
    final service = appointment.serviceId != null
        ? await _serviceDao.get(appointment.serviceId!)
        : null;
    return [
      AppointmentService(
        appointmentId: appointment.id ?? 0,
        serviceId: appointment.serviceId,
        categoryId: appointment.categoryId,
        serviceTypeId: appointment.serviceTypeId,
        categoryNameSnapshot: service?.categoryName ?? '',
        serviceTypeNameSnapshot: service?.serviceTypeName,
        serviceNameSnapshot: appointment.serviceNameSnapshot,
        price: service?.defaultPrice ?? 0.0,
        total: service?.defaultPrice ?? 0.0,
      ),
    ];
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _appointmentDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(
      () => _appointmentDate = DateTime(picked.year, picked.month, picked.day),
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked == null) return;
    setState(() => _startTime = picked);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_selectedCustomer == null) {
      _showMessage(tr('Please select a customer.'));
      return;
    }
    if (_selectedServices.isEmpty) {
      _showMessage(tr('Please add at least one service.'));
      return;
    }
    if (_booking != null) {
      if (_eventName.text.trim().isEmpty) {
        _showMessage(tr('Please enter the name of the event.'));
        return;
      }
      final prices = sharePrice(_agreedPrice, [
        for (final s in _selectedServices) s.usualPrice,
      ]);
      for (final (i, s) in _selectedServices.indexed) {
        s.price = prices[i];
      }
    }

    setState(() => _isSaving = true);
    try {
      final appointmentDate = _dateOnly(_appointmentDate);
      final startTime = _timeOnly(_startTime);
      final firstService = _selectedServices.first;
      double? packageNormalTotal;
      double? packagePrice;
      double? packageDiscount;
      String? packageNameSnapshot;
      if (_selectedPackage != null) {
        packageNormalTotal = _selectedPackage!.services.fold<double>(
          0.0,
          (sum, ps) => sum + ps.normalPrice * ps.quantity,
        );
        packagePrice = _selectedServices
            .where((e) => e.packageId == _selectedPackage!.id)
            .fold<double>(0.0, (sum, e) => sum + e.total);
        packageDiscount = packageNormalTotal - packagePrice;
        packageNameSnapshot = _selectedPackage!.name;
      }
      final appointment = Appointment(
        id: _existingAppointment?.id,
        customerId: _selectedCustomer!.id!,
        serviceId: firstService.serviceId,
        categoryId: firstService.categoryId,
        serviceTypeId: firstService.serviceTypeId,
        serviceNameSnapshot: firstService.serviceName,
        appointmentDate: appointmentDate,
        startTime: startTime,
        endTime: _endTime,
        status: _existingAppointment?.status ?? AppointmentStatus.pending,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        visitId: _existingAppointment?.visitId,
        reminderMinutesBefore: _reminderMinutesBefore,
        createdDate:
            _existingAppointment?.createdDate ??
            DateTime.now().toIso8601String(),
        updatedDate: _existingAppointment == null
            ? null
            : DateTime.now().toIso8601String(),
        customerName: _selectedCustomer!.name,
        customerPhone: _selectedCustomer!.phone,
        packageId: _selectedPackage?.id,
        packageNameSnapshot: packageNameSnapshot,
        packageNormalTotal: packageNormalTotal,
        packagePrice: packagePrice,
        packageDiscount: packageDiscount,
        seriesId: _existingAppointment?.seriesId,
        bookingId: _booking?.id,
        eventName: _booking == null ? null : _eventName.text.trim(),
      );

      final serviceRows = _selectedServices
          .map(
            (s) => AppointmentService(
              appointmentId: _existingAppointment?.id ?? 0,
              serviceId: s.serviceId,
              categoryId: s.categoryId,
              serviceTypeId: s.serviceTypeId,
              categoryNameSnapshot: s.categoryName,
              serviceTypeNameSnapshot: s.serviceTypeName,
              serviceNameSnapshot: s.serviceName,
              price: s.price,
              quantity: s.quantity,
              total: s.total,
              createdAt: DateTime.now().toIso8601String(),
              isPackageItem: s.isPackageItem,
              packageId: s.packageId,
              normalPriceSnapshot: s.normalPrice,
              staffId: s.staffId,
            ),
          )
          .toList();

      if (!mounted) return;
      final provider = context.read<AppointmentProvider>();
      final toSave = await _withRepeats(appointment, provider);
      if (toSave == null || !mounted) return;
      for (final a in toSave) {
        a.services = serviceRows;
      }
      if (appointment.status == AppointmentStatus.pending) {
        final others = await provider.getOverlapping(toSave);
        if (!mounted || (others.isNotEmpty && !await _confirmOverlap(others)))
          return;
      }
      if (_reminderMinutesBefore != null &&
          appointment.status == AppointmentStatus.pending) {
        await _allowReminders();
        if (!mounted) return;
      }
      if (_existingAppointment == null) {
        await provider.addAppointments(toSave, services: serviceRows);
      } else {
        await provider.updateAppointments(toSave, services: serviceRows);
      }

      if (mounted && _shouldConfirm(appointment)) {
        await sendConfirmation(context, toSave);
      }
      if (mounted) context.pop(true);
    } catch (e) {
      debugPrint('Saving an appointment failed: $e');
      _showMessage(
        e is UserMessageException
            ? e.message
            : tr('The appointment could not be saved. Please try again.'),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Asks for what reminders need, the first time one is set. The appointment
  /// is saved whatever the answers are.
  Future<void> _allowReminders() async {
    final notifications = NotificationService.instance;
    final settings = context.read<SettingsProvider>();
    await notifications.askToNotify();
    if (settings.wasAskedForAlarms ||
        await notifications.canRemindOnTime() ||
        !mounted)
      return;
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Get Reminders on Time?')),
        content: Text(
          tr(
            'Android may show reminders late unless you allow alarms for this '
            'app. Turn on the switch on the next page, then come back.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Not Now')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Open Settings')),
          ),
        ],
      ),
    );
    await settings.setAskedForAlarms();
    if (open ?? false) await notifications.askToRemindOnTime();
  }

  /// [appointment] with the others to save alongside it: its repeats when new,
  /// or the later ones of its series if the user wants those changed too. Null
  /// when the user went back or a repeat isn't possible.
  Future<List<Appointment>?> _withRepeats(
    Appointment appointment,
    AppointmentProvider provider,
  ) async {
    final existing = _existingAppointment;
    if (existing == null) {
      if (_repeatWeeks == null) return [appointment];
      final dates = [
        for (var i = 0; i < _repeatCount; i++)
          _dateOnly(
            DateUtils.addDaysToDate(_appointmentDate, i * 7 * _repeatWeeks!),
          ),
      ];
      if (_selectedPackage != null) {
        final check = await context.read<PackageProvider>().validate(
          _selectedPackage!.id!,
          dates.last,
        );
        if (!check.isValid) {
          _showMessage(
            tr(
              'The package must be valid for every repeat, up to '
              '{dateTime}.',
              {
                'dateTime': AppFormatters.formatDate(
                  DateTime.parse(dates.last),
                ),
              },
            ),
          );
          return null;
        }
      }
      return [
        for (final date in dates) appointment.copyWith(appointmentDate: date),
      ];
    }

    final later = await provider.getLaterInSeries(existing);
    if (later.isEmpty) return [appointment];
    if (!mounted) return null;
    final all = await askIncludeLater(
      context,
      title: tr('Change Repeat Bookings?'),
      later: later.length,
    );
    if (all == null) return null;
    // Later ones move by as many days as this one.
    final days = DateUtils.dateOnly(
      _appointmentDate,
    ).difference(DateTime.parse(existing.appointmentDate)).inDays;
    return [
      appointment,
      if (all)
        for (final a in later)
          appointment.copyWith(
            id: a.id,
            createdDate: a.createdDate,
            appointmentDate: _dateOnly(
              DateUtils.addDaysToDate(DateTime.parse(a.appointmentDate), days),
            ),
          ),
    ];
  }

  /// Whether to offer a message: for a new or moved appointment that is still
  /// to come.
  bool _shouldConfirm(Appointment a) {
    final old = _existingAppointment;
    final moved =
        old == null ||
        old.appointmentDate != a.appointmentDate ||
        old.startTime != a.startTime;
    return moved &&
        a.status == AppointmentStatus.pending &&
        DateTime.parse(
          '${a.appointmentDate}T${a.startTime}',
        ).isAfter(DateTime.now());
  }

  Future<bool> _confirmOverlap(List<Appointment> others) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Time Already Booked')),
          content: SingleChildScrollView(
            child: Text(
              [
                tr('This appointment overlaps with:'),
                for (final a in others)
                  '• ${AppFormatters.formatDayMonth(DateTime.parse(a.appointmentDate))}, '
                      '${a.startTime} - ${Appointment.timeOf(a.endMinutes)} '
                      '${a.customerName ?? ''} (${a.serviceNameSnapshot})',
              ].join('\n'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Go Back')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Book Anyway')),
            ),
          ],
        ),
      ) ??
      false;

  /// Minutes the chosen services take together. Those without a duration add
  /// nothing.
  int get _totalMinutes => _selectedServices.fold(
    0,
    (sum, item) => sum + (_durations[item.serviceId] ?? 0) * item.quantity,
  );

  /// When the appointment ends, or null if no chosen service has a duration.
  String? get _endTime => _totalMinutes == 0
      ? null
      : Appointment.timeOf(
          _startTime.hour * 60 + _startTime.minute + _totalMinutes,
        );

  double get _selectedServicesTotal =>
      _selectedServices.fold(0, (sum, item) => sum + item.total);

  void _toggleService(Service service) {
    final index = _selectedServices.indexWhere(
      (s) => s.serviceId == service.id,
    );
    if (index != -1) return _removeSelectedService(index);
    final price = _priceOf(service);
    setState(() {
      _selectedServices.add(
        _AppointmentServiceEntry(
          serviceId: service.id,
          categoryId: service.categoryId,
          serviceTypeId: service.serviceTypeId,
          categoryName: service.categoryName ?? '',
          serviceTypeName: service.serviceTypeName,
          serviceName: service.name,
          price: price,
        ),
      );
      _suggestPrice();
    });
  }

  /// What [service] costs the chosen customer, in whole rupees.
  double _priceOf(Service service) =>
      _customPrices[service.id]?.toDouble() ??
      service.defaultPrice.roundToDouble();

  /// Goes over to the special prices of the chosen customer. An appointment
  /// that was already booked keeps its prices.
  Future<void> _loadCustomPrices() async {
    final customer = _selectedCustomer;
    final services = context.read<ServiceProvider>().allServices;
    final prices = customer == null
        ? const <int, int>{}
        : await CustomPriceDao().getPricesFor(customer.id!);
    if (!mounted || _selectedCustomer?.id != customer?.id) return;
    setState(() {
      _customPrices = prices;
      if (_existingAppointment != null) return;
      for (final item in _selectedServices) {
        final service = services
            .where((s) => s.id == item.serviceId)
            .firstOrNull;
        if (service == null || item.isPackageItem) continue;
        item.price = item.usualPrice = _priceOf(service);
      }
      _suggestPrice();
    });
  }

  Future<void> _chooseServices() {
    final categories = context.read<CategoryProvider>().activeCategories;
    final services = context
        .read<ServiceProvider>()
        .allServices
        .where((s) => s.isActive)
        .toList();
    return showAppSheet<void>(
      context,
      title: tr('Services'),
      builder: (dialog) => StatefulBuilder(
        builder: (sheet, rebuild) {
          Widget row(Service service) {
            final entry = _selectedServices
                .where((s) => s.serviceId == service.id)
                .firstOrNull;
            return ServiceSelectRow(
              key: ValueKey(service.id),
              service: service.copyWith(defaultPrice: _priceOf(service)),
              amount: entry?.price,
              fixedAmount: true,
              note: entry?.isPackageItem ?? false ? tr('In the package') : null,
              onToggle: () {
                _toggleService(service);
                rebuild(() {});
              },
              onAmountChanged: (_) {},
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (services.isEmpty)
                Text(
                  tr('Add a service first, under Services.'),
                  style: dialog.text.body,
                )
              else
                ServicePicker(
                  categories: categories,
                  services: services,
                  rowBuilder: row,
                  chosen: [
                    for (final s in services)
                      if (_selectedServices.any((e) => e.serviceId == s.id))
                        (serviceId: s.id, row: row(s)),
                  ],
                  chosenLabel: tr('Chosen'),
                ),
              const SizedBox(height: AppSpace.l),
              ElevatedButton(
                onPressed: () => Navigator.pop(sheet),
                child: Text(tr('Done')),
              ),
            ],
          );
        },
      ),
    );
  }

  void _removeSelectedService(int index) {
    setState(() {
      if (_selectedServices[index].isPackageItem) {
        _removePackage();
      } else {
        _selectedServices.removeAt(index);
      }
      _suggestPrice();
    });
  }

  void _changeSelectedServiceQuantity(int index, int delta) {
    setState(() {
      final item = _selectedServices[index];
      if (item.isPackageItem)
        return; // package quantities are fixed at selection time
      final next = item.quantity + delta;
      if (next <= 0) {
        _selectedServices.removeAt(index);
      } else {
        item.quantity = next;
      }
      _suggestPrice();
    });
  }

  /// Removes all services that belong to the currently-selected package and
  /// clears the package selection. Does NOT touch the service master data.
  void _removePackage() {
    _selectedServices.removeWhere((e) => e.isPackageItem);
    _selectedPackage = null;
  }

  /// Opens the package picker for the current appointment date, re-validates
  /// the chosen package, then replaces any previously-selected package with
  /// the newly chosen one and auto-adds its services.
  Future<void> _addPackage() async {
    final dateStr = _dateOnly(_appointmentDate);
    final picked = await showPackagePickerSheet(context, dateStr);
    if (picked == null || !mounted) return;

    final validation = await context.read<PackageProvider>().validate(
      picked.id!,
      dateStr,
    );
    if (!validation.isValid || validation.package == null) {
      if (!mounted) return;
      _showMessage(
        validation.message ??
            tr('This package is not valid for the selected date.'),
      );
      return;
    }
    final validated = validation.package!;

    setState(() {
      _removePackage();
      _selectedPackage = validated;
      for (final ps in validated.services) {
        _selectedServices.add(
          _AppointmentServiceEntry(
            serviceId: ps.serviceId,
            categoryId: ps.categoryId,
            serviceTypeId: ps.serviceTypeId,
            categoryName: ps.categoryNameSnapshot,
            serviceTypeName: ps.serviceTypeNameSnapshot,
            serviceName: ps.serviceNameSnapshot,
            price: ps.packageServiceAmount,
            quantity: ps.quantity,
            packageId: validated.id,
            normalPrice: ps.normalPrice,
          ),
        );
      }
    });
  }

  Widget _buildSelectedServiceRow(int index) {
    final item = _selectedServices[index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.l,
        AppSpace.xs,
        AppSpace.xs,
        AppSpace.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.serviceName, style: context.text.row),
                Text(
                  [
                    if (_booking == null)
                      AppFormatters.formatCurrency(item.price)
                    else
                      tr('Usually {usualPrice}', {
                        'usualPrice': AppFormatters.formatCurrency(
                          item.usualPrice,
                        ),
                      }),
                    if (item.isPackageItem) tr('in the package'),
                    if (item.isPackageItem && item.quantity > 1)
                      '×${item.quantity}',
                  ].join(', '),
                  style: context.text.label,
                ),
              ],
            ),
          ),
          if (item.isPackageItem)
            const SizedBox(height: 48)
          else ...[
            IconButton(
              icon: Icon(
                item.quantity == 1
                    ? Icons.delete_outline_rounded
                    : Icons.remove_rounded,
                size: 20,
              ),
              tooltip: item.quantity == 1
                  ? tr('Remove {serviceName}', {
                      'serviceName': item.serviceName,
                    })
                  : tr('One less'),
              onPressed: () => _changeSelectedServiceQuantity(index, -1),
            ),
            if (_booking == null) ...[
              Text('${item.quantity}', style: context.text.row),
              IconButton(
                icon: const Icon(Icons.add_rounded, size: 20),
                tooltip: tr('One more'),
                onPressed: () => _changeSelectedServiceQuantity(index, 1),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildPackageRow() {
    final pkg = _selectedPackage!;
    final normal = pkg.services.fold(
      0.0,
      (sum, ps) => sum + ps.normalPrice * ps.quantity,
    );
    final charged = _selectedServices
        .where((e) => e.packageId == pkg.id)
        .fold(0.0, (sum, e) => sum + e.total);
    return AppRow(
      leading: Icon(
        Icons.card_giftcard_rounded,
        color: context.colors.textSecondary,
      ),
      title: pkg.name,
      subtitle: normal > charged
          ? tr(
              '{charged} instead of '
              '{normal}',
              {
                'charged': AppFormatters.formatCurrency(charged),
                'normal': AppFormatters.formatCurrency(normal),
              },
            )
          : AppFormatters.formatCurrency(charged),
      trailing: IconButton(
        icon: const Icon(Icons.close_rounded, size: 20),
        tooltip: tr('Remove Package'),
        onPressed: () => setState(_removePackage),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    showMessage(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        title: Text(switch ((
          widget.appointmentId == null,
          _booking == null && widget.bookingId == null,
        )) {
          (true, true) => tr('New Appointment'),
          (true, false) => tr('New Event'),
          (false, true) => tr('Edit Appointment'),
          (false, false) => tr('Edit Event'),
        }),
      ),
      body: whenLoaded(
        () => ListView(
          padding: const EdgeInsets.all(AppSpace.l),
          children: [
            if (_booking != null) ..._eventFields(),
            SectionHeader(title: tr('Customer')),
            const SizedBox(height: AppSpace.s),
            _buildCustomer(),
            const SizedBox(height: AppSpace.xl),
            SectionHeader(title: tr('Services')),
            const SizedBox(height: AppSpace.s),
            if (_selectedServices.isNotEmpty) ...[
              AppCard(
                divided: true,
                children: [
                  if (_selectedPackage != null) _buildPackageRow(),
                  for (int i = 0; i < _selectedServices.length; i++)
                    _buildSelectedServiceRow(i),
                  ...staffRow(
                    context,
                    staff: _staff,
                    services: [
                      for (final s in _selectedServices)
                        (name: s.serviceName, staffId: s.staffId),
                    ],
                    onChanged: (i, id) =>
                        setState(() => _selectedServices[i].staffId = id),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s),
            ],
            ButtonRow([
              OutlinedButton.icon(
                onPressed: _chooseServices,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(tr('Add Service')),
              ),
              if (_booking == null && context.shows(AppFeature.packages))
                OutlinedButton.icon(
                  onPressed: _addPackage,
                  icon: const Icon(Icons.card_giftcard_rounded, size: 20),
                  label: Text(tr('Package')),
                ),
            ]),
            if (_booking != null) ...[
              const SizedBox(height: AppSpace.l),
              TextField(
                controller: _agreed,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(7),
                ],
                decoration: InputDecoration(
                  labelText: tr('Agreed Price'),
                  prefixText: '₹ ',
                  helperText: tr(
                    'For the whole event. The bill comes to this price.',
                  ),
                  helperMaxLines: 2,
                ),
                onChanged: (_) => setState(() => _hasOwnPrice = true),
              ),
            ],
            const SizedBox(height: AppSpace.xl),
            SectionHeader(title: tr('Date and Time')),
            const SizedBox(height: AppSpace.s),
            AppCard(
              divided: true,
              children: [
                AppRow(
                  title: tr('Appointment Date'),
                  trailing: Text(
                    AppFormatters.formatDate(_appointmentDate),
                    style: context.text.row,
                  ),
                  onTap: _pickDate,
                ),
                AppRow(
                  title: tr('Start Time'),
                  subtitle: _endTime == null
                      ? null
                      : tr('Ends at {endTime} ({totalMinutes} minutes)', {
                          'endTime': _endTime,
                          'totalMinutes': _totalMinutes,
                        }),
                  trailing: Text(
                    _timeOnly(_startTime),
                    style: context.text.row,
                  ),
                  onTap: _pickTime,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.m),
            DropdownButtonFormField<int?>(
              isExpanded: true,
              initialValue: _reminderMinutesBefore,
              decoration: InputDecoration(
                labelText: tr('Reminder'),
                prefixIcon: const Icon(Icons.notifications_active_rounded),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: Text(tr('No reminder')),
                ),
                DropdownMenuItem<int?>(
                  value: 15,
                  child: Text(tr('15 minutes before')),
                ),
                DropdownMenuItem<int?>(
                  value: 30,
                  child: Text(tr('30 minutes before')),
                ),
                DropdownMenuItem<int?>(
                  value: 60,
                  child: Text(tr('1 hour before')),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _reminderMinutesBefore = value),
            ),
            if (widget.appointmentId == null && _booking == null) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                isExpanded: true,
                initialValue: _repeatWeeks,
                decoration: InputDecoration(
                  labelText: tr('Repeat'),
                  prefixIcon: const Icon(Icons.repeat_rounded),
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(tr('Does not repeat')),
                  ),
                  DropdownMenuItem<int?>(
                    value: 1,
                    child: Text(tr('Every week')),
                  ),
                  for (final weeks in const [2, 3, 4, 6, 8, 12])
                    DropdownMenuItem<int?>(
                      value: weeks,
                      child: Text(tr('Every {weeks} weeks', {'weeks': weeks})),
                    ),
                ],
                onChanged: (value) => setState(() => _repeatWeeks = value),
              ),
              if (_repeatWeeks != null) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _repeatCount,
                  decoration: InputDecoration(
                    labelText: tr('Number of Appointments'),
                    prefixIcon: const Icon(Icons.numbers_rounded),
                    helperText: tr('The last is on {dateUtils}', {
                      'dateUtils': AppFormatters.formatDate(
                        DateUtils.addDaysToDate(
                          _appointmentDate,
                          (_repeatCount - 1) * 7 * _repeatWeeks!,
                        ),
                      ),
                    }),
                  ),
                  items: [
                    for (var n = 2; n <= 12; n++)
                      DropdownMenuItem(value: n, child: Text('$n')),
                  ],
                  onChanged: (value) => setState(() => _repeatCount = value!),
                ),
              ],
            ],
            const SizedBox(height: AppSpace.m),
            TextFormField(
              controller: _notesController,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(labelText: tr('Notes (Optional)')),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        label: tr('Total'),
        value: _selectedServices.isEmpty
            ? null
            : AppFormatters.formatCurrency(
                _booking == null ? _selectedServicesTotal : _agreedPrice,
              ),
        button: ElevatedButton(
          onPressed: _isSaving || isLoading || loadFailed ? null : _save,
          child: Text(
            _isSaving
                ? tr('Saving...')
                : _booking == null
                ? tr('Save Appointment')
                : tr('Save Event'),
          ),
        ),
      ),
    );
  }

  List<Widget> _eventFields() => [
    TextField(
      controller: _eventName,
      textCapitalization: TextCapitalization.words,
      maxLength: 40,
      decoration: InputDecoration(labelText: tr('Event *'), counterText: ''),
    ),
    const SizedBox(height: AppSpace.s),
    Wrap(
      spacing: AppSpace.s,
      children: [
        for (final name in _eventNames)
          ActionChip(
            label: Text(name),
            onPressed: () => setState(() => _eventName.text = name),
          ),
      ],
    ),
    const SizedBox(height: AppSpace.xl),
  ];

  Widget _buildCustomer() {
    final customer = _selectedCustomer;
    return AppCard(
      divided: true,
      children: [
        AppRow(
          leading: customer == null
              ? Icon(
                  Icons.person_search_rounded,
                  color: context.colors.textSecondary,
                )
              : InitialsAvatar(customer.name),
          title: customer?.name ?? tr('Choose Customer'),
          subtitle: customer == null
              ? null
              : context.watch<CustomerProvider>().detailsOf(customer),
          onTap: _booking == null ? _chooseCustomer : null,
        ),
        if (_missed[customer?.id] case final int missed)
          Notice(
            missed == 1
                ? tr('{customer} has missed 1 appointment.', {
                    'customer': customer!.name,
                  })
                : tr('{customer} has missed {missed} appointments.', {
                    'customer': customer!.name,
                    'missed': missed,
                  }),
            tone: NoticeTone.warning,
            rounded: false,
          ),
        if (customer == null)
          AppRow(
            leading: Icon(
              Icons.person_add_alt_rounded,
              color: context.colors.textSecondary,
            ),
            title: tr('New Customer'),
            onTap: _createNewCustomer,
          ),
      ],
    );
  }

  Future<void> _chooseCustomer() async {
    final chosen = await showChooseCustomerDialog(
      context,
      _customers,
      title: tr('Choose Customer'),
    );
    if (chosen != null && mounted) {
      setState(() => _selectedCustomer = chosen);
      await trySave(context, _loadCustomPrices, failure: tr('Could not load.'));
    }
  }

  Future<void> _createNewCustomer() async {
    final created = await showNewCustomerDialog(context);
    if (created != null && mounted) {
      setState(() {
        if (!_customers.any((c) => c.id == created.id)) {
          _customers = [..._customers, created];
        }
        _selectedCustomer = created;
      });
      await trySave(context, _loadCustomPrices, failure: tr('Could not load.'));
    }
  }

  TimeOfDay _parseTimeOfDay(String value) {
    final parts = value.split(':');
    return TimeOfDay(
      hour: parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
  }

  String _dateOnly(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _timeOnly(TimeOfDay value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}

/// One service the user has added to the appointment being booked. Mirrors
/// the `_BillItem` used on the New Visit screen so the same service becomes
/// the same visit-service line item once the appointment is completed.
class _AppointmentServiceEntry {
  final int? serviceId;
  final int? categoryId;
  final int? serviceTypeId;
  final String categoryName;
  final String? serviceTypeName;
  final String serviceName;
  double price;
  int quantity;
  int? staffId;

  /// The service's own price, by which an event's agreed price is shared.
  double usualPrice;

  /// Set when this entry was auto-added as part of a package; [normalPrice]
  /// preserves the service's own default price alongside the (possibly
  /// discounted) package [price] without ever touching the service master.
  final int? packageId;
  final double? normalPrice;
  bool get isPackageItem => packageId != null;

  _AppointmentServiceEntry({
    this.serviceId,
    this.categoryId,
    this.serviceTypeId,
    required this.categoryName,
    this.serviceTypeName,
    required this.serviceName,
    required this.price,
    double? usualPrice,
    this.quantity = 1,
    this.staffId,
    this.packageId,
    this.normalPrice,
  }) : usualPrice = usualPrice ?? price;

  double get total => price * quantity;
}
