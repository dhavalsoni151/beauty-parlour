import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/appointment_models.dart';
import '../../core/models/message_template.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/message_template_dialog.dart';
import 'appointment_calendar.dart';
import 'appointment_dialogs.dart';
import 'waiting_list_screen.dart';

enum _View { list, day, week }

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  DateTime _selectedDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  AppointmentStatus? _statusFilter;
  _View _view = _View.list;

  /// The days on show: Monday to Sunday in the week view, otherwise one.
  List<DateTime> get _days {
    final d = _selectedDate;
    if (_view != _View.week) return [d];
    return [for (var i = 1; i <= 7; i++) DateTime(d.year, d.month, d.day - d.weekday + i)];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAppointments());
  }

  Future<void> _loadAppointments() async {
    await context.read<AppointmentProvider>().loadAppointments(
          startDate: isoDate(_days.first),
          endDate: isoDate(DateUtils.addDaysToDate(_days.last, 1)),
          status: _statusFilter,
        );
    if (mounted) {
      await context.read<AppointmentProvider>().loadUpcomingAppointments();
    }
  }

  /// Goes back or on by one day or week.
  Future<void> _move(int direction) async {
    setState(() => _selectedDate =
        DateUtils.addDaysToDate(_selectedDate, direction * (_view == _View.week ? 7 : 1)));
    await _loadAppointments();
  }

  Future<void> _book(DateTime day, [int? minutes]) async {
    _selectedDate = day;
    await context.push('/appointment/new?date=${isoDate(day)}'
        '${minutes == null ? '' : '&time=$minutes'}');
    if (mounted) await _loadAppointments();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _selectedDate = DateTime(picked.year, picked.month, picked.day));
    await _loadAppointments();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Appointments'),
        actions: [
          IconButton(
            icon: const Icon(Icons.hourglass_empty_rounded),
            tooltip: 'Waiting list',
            onPressed: () async {
              await context.push('/waiting-list');
              if (mounted) await _loadAppointments();
            },
          ),
          IconButton(
            icon: const Icon(Icons.edit_note_rounded),
            tooltip: 'Edit appointment message',
            onPressed: () => showMessageTemplateDialog(context, MessageTemplate.appointment),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _book(_selectedDate),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Appointment'),
      ),
      body: Consumer<AppointmentProvider>(
        builder: (context, provider, _) {
          final grouped = <String, List<Appointment>>{};
          for (final appointment in provider.appointments) {
            grouped.putIfAbsent(appointment.startTime, () => []).add(appointment);
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _loadAppointments,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                _DateFilterCard(
                  selectedDate: _selectedDate,
                  lastDate: _view == _View.week ? _days.last : null,
                  firstDate: _days.first,
                  onPrevious: () => _move(-1),
                  onNext: () => _move(1),
                  onPickDate: _pickDate,
                ),
                const SizedBox(height: 12),
                SegmentedButton<_View>(
                  segments: const [
                    ButtonSegment(value: _View.list, label: Text('List')),
                    ButtonSegment(value: _View.day, label: Text('Day')),
                    ButtonSegment(value: _View.week, label: Text('Week')),
                  ],
                  selected: {_view},
                  onSelectionChanged: (choice) {
                    setState(() => _view = choice.first);
                    _loadAppointments();
                  },
                ),
                const SizedBox(height: 12),
                _StatusFilterChips(
                  value: _statusFilter,
                  onChanged: (status) async {
                    setState(() => _statusFilter = status);
                    await _loadAppointments();
                  },
                ),
                const SizedBox(height: 16),
                if (provider.isLoading)
                  const LinearProgressIndicator(color: AppColors.primary)
                else if (provider.loadFailed)
                  LoadError(onRetry: provider.retry)
                else if (_view != _View.list)
                  AppointmentCalendar(
                    days: _days,
                    focusDay: _selectedDate,
                    // Cancelled ones would hide free time, unless asked for.
                    appointments: [
                      for (final a in provider.appointments)
                        if (_statusFilter != null || a.status != AppointmentStatus.cancelled) a,
                    ],
                    onOpen: (a) async {
                      _selectedDate = DateTime.parse(a.appointmentDate);
                      await context.push('/appointment/${a.id}');
                      if (mounted) await _loadAppointments();
                    },
                    onBook: _book,
                  )
                else if (grouped.isEmpty)
                  const SizedBox(
                    height: 360,
                    child: EmptyState(
                      title: 'No appointments',
                      subtitle: 'Schedule an appointment for this day to see it here.',
                      icon: Icons.event_busy_rounded,
                    ),
                  )
                else
                  ...grouped.entries.map((entry) => _TimeGroup(
                        time: entry.key,
                        appointments: entry.value,
                        onActionComplete: _loadAppointments,
                      )),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One appointment, opened from its notification.
class AppointmentScreen extends StatefulWidget {
  final int appointmentId;
  const AppointmentScreen({super.key, required this.appointmentId});

  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AppointmentScreenState extends State<AppointmentScreen> with LoadsData {
  late final AppointmentProvider _provider = context.read<AppointmentProvider>();
  Appointment? _appointment;

  @override
  void initState() {
    super.initState();
    _provider.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) loadData(_load);
    });
  }

  @override
  void dispose() {
    _provider.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _load() async {
    _appointment = await _provider.getAppointment(widget.appointmentId);
  }

  /// Follows changes made from here or from the bill, without a spinner.
  Future<void> _refresh() async {
    if (isLoading || loadFailed) return;
    try {
      await _load();
    } catch (e) {
      debugPrint('Refreshing an appointment failed: $e');
      return;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Appointment')),
      body: whenLoaded(() {
        final appointment = _appointment;
        if (appointment == null) {
          return const EmptyState(
            title: 'Appointment Not Found',
            subtitle: 'It may have been deleted.',
            icon: Icons.event_busy_rounded,
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              AppFormatters.formatDate(DateTime.parse(appointment.appointmentDate)),
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primary),
            ),
            const SizedBox(height: 8),
            _AppointmentCard(appointment: appointment, onActionComplete: () async {}),
          ],
        );
      }),
    );
  }
}

class _DateFilterCard extends StatelessWidget {
  final DateTime selectedDate;
  final DateTime firstDate;

  /// Set when several days are on show.
  final DateTime? lastDate;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPickDate;

  const _DateFilterCard({
    required this.selectedDate,
    required this.firstDate,
    this.lastDate,
    required this.onPrevious,
    required this.onNext,
    required this.onPickDate,
  });

  @override
  Widget build(BuildContext context) {
    final isToday = DateUtils.isSameDay(selectedDate, DateTime.now());
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous',
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: InkWell(
              onTap: onPickDate,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Text(
                      lastDate != null
                          ? 'Week'
                          : isToday
                              ? 'Today'
                              : AppFormatters.formatDayMonth(selectedDate),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textHint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lastDate == null
                          ? AppFormatters.formatDate(selectedDate)
                          : '${AppFormatters.formatDayMonth(firstDate)} - ${AppFormatters.formatDate(lastDate!)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next',
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _StatusFilterChips extends StatelessWidget {
  final AppointmentStatus? value;
  final ValueChanged<AppointmentStatus?> onChanged;

  const _StatusFilterChips({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final options = <AppointmentStatus?>[
      null,
      AppointmentStatus.pending,
      AppointmentStatus.completed,
      AppointmentStatus.notAttended,
      AppointmentStatus.cancelled,
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((status) {
          final selected = value == status;
          final label = status == null ? 'All' : status.label;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(label),
              selected: selected,
              onSelected: (_) => onChanged(status),
              labelStyle: TextStyle(
                color: selected ? Colors.white : AppColors.textSecondary,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              selectedColor: AppColors.primary,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: selected ? AppColors.primary : AppColors.divider,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _TimeGroup extends StatelessWidget {
  final String time;
  final List<Appointment> appointments;
  final Future<void> Function() onActionComplete;

  const _TimeGroup({
    required this.time,
    required this.appointments,
    required this.onActionComplete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              time,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
          ...appointments.map((appointment) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _AppointmentCard(
                  appointment: appointment,
                  onActionComplete: onActionComplete,
                ),
              )),
        ],
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  final Appointment appointment;
  final Future<void> Function() onActionComplete;

  const _AppointmentCard({
    required this.appointment,
    required this.onActionComplete,
  });

  bool get _canEdit => appointment.status == AppointmentStatus.pending;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.event_available_rounded, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        appointment.customerName ?? 'Customer #${appointment.customerId}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    AppointmentStatusBadge(status: appointment.status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  appointment.services.length > 1
                      ? '${appointment.serviceNameSnapshot} +${appointment.services.length - 1} more'
                      : appointment.serviceNameSnapshot,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  appointment.endTime == null
                      ? appointment.startTime
                      : '${appointment.startTime} - ${appointment.endTime}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textHint),
                ),
                if ((appointment.customerPhone ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    appointment.customerPhone!,
                    style: const TextStyle(fontSize: 12, color: AppColors.textHint),
                  ),
                ],
                if ((appointment.notes ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    appointment.notes!.trim(),
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (_canEdit)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, color: AppColors.textHint),
              onSelected: (value) => _handleAction(context, value),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'confirm',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.chat_rounded),
                    title: Text('Send Confirmation'),
                  ),
                ),
                PopupMenuItem(
                  value: 'complete',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.check_circle_rounded),
                    title: Text('Mark Completed'),
                  ),
                ),
                PopupMenuItem(
                  value: 'notAttended',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.person_off_rounded),
                    title: Text('Mark Not Attended'),
                  ),
                ),
                PopupMenuItem(
                  value: 'cancel',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.event_busy_rounded),
                    title: Text('Cancel Appointment'),
                  ),
                ),
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.edit_rounded),
                    title: Text('Edit'),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.delete_outline_rounded),
                    title: Text('Delete'),
                  ),
                ),
              ],
            )
          else
            const SizedBox(width: 12),
        ],
      ),
    );
  }

  Future<void> _handleAction(BuildContext context, String value) async {
    final provider = context.read<AppointmentProvider>();
    await trySave(context, () async {
      if (value == 'edit') {
        await context.push('/appointment/${appointment.id}/edit');
      } else if (value == 'confirm') {
        await sendConfirmation(context, [appointment]);
      } else if (value == 'complete') {
        final confirmed = await ConfirmDialog.show(
          context,
          title: 'Mark appointment completed?',
          message: 'You will review and confirm the visit details before it is saved.',
          confirmLabel: 'Continue',
          confirmColor: AppColors.success,
        );
        if (!confirmed) return;
        if (context.mounted) {
          context.push('/new-visit?fromAppointmentId=${appointment.id}');
        }
      } else if (value == 'notAttended') {
        final confirmed = await ConfirmDialog.show(
          context,
          title: 'Mark not attended?',
          message: 'This appointment will be marked as not attended.',
          confirmLabel: 'Mark Not Attended',
          confirmColor: AppColors.warning,
        );
        if (!confirmed) return;
        await provider.markNotAttended(appointment.id!);
      } else if (value == 'cancel') {
        final later = await provider.getLaterInSeries(appointment);
        if (!context.mounted) return;
        final all = later.isNotEmpty
            ? await askIncludeLater(context, title: 'Cancel appointment?', later: later.length)
            : await ConfirmDialog.show(
                context,
                title: 'Cancel appointment?',
                message: 'This appointment will be marked as cancelled.',
                confirmLabel: 'Cancel Appointment',
                confirmColor: AppColors.error,
              )
                ? false
                : null;
        if (all == null) return;
        await provider.cancelAppointments([
          appointment.id!,
          if (all) ...later.map((a) => a.id!),
        ]);
        if (context.mounted) await offerFreedTimes(context, [appointment, if (all) ...later]);
      } else if (value == 'delete') {
        final later = await provider.getLaterInSeries(appointment);
        if (!context.mounted) return;
        final all = later.isNotEmpty
            ? await askIncludeLater(context, title: 'Delete appointment?', later: later.length)
            : await ConfirmDialog.show(
                context,
                title: 'Delete appointment?',
                message: 'This only works for appointments not linked to a visit.',
                confirmLabel: 'Delete',
                confirmColor: AppColors.error,
              )
                ? false
                : null;
        if (all == null) return;
        await provider.deleteAppointments([
          appointment.id!,
          if (all) ...later.map((a) => a.id!),
        ]);
        if (context.mounted) await offerFreedTimes(context, [appointment, if (all) ...later]);
      }
      await onActionComplete();
    }, failure: 'The appointment could not be updated. Please try again.');
  }
}
