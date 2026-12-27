import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/appointment_models.dart';
import '../../core/models/message_template.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/theme/app_theme.dart';
import 'advance_section.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/message_template_dialog.dart';
import 'appointment_calendar.dart';
import 'appointment_dialogs.dart';
import 'waiting_list_screen.dart';
import '../../shared/widgets/design.dart';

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
      backgroundColor: context.colors.background,
      appBar: AppBar(
        title: Text(tr('Appointments')),
        actions: [
          IconButton(
            icon: const Icon(Icons.hourglass_empty_rounded),
            tooltip: tr('Waiting list'),
            onPressed: () async {
              await context.push('/waiting-list');
              if (mounted) await _loadAppointments();
            },
          ),
          IconButton(
            icon: const Icon(Icons.edit_note_rounded),
            tooltip: tr('Edit appointment message'),
            onPressed: () => showMessageTemplateDialog(context, MessageTemplate.appointment),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _book(_selectedDate),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('Add Appointment')),
      ),
      body: Consumer<AppointmentProvider>(
        builder: (context, provider, _) {
          final page = RefreshIndicator(
            color: context.brandColor,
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
                  segments: [
                    ButtonSegment(value: _View.list, label: Text(tr('List'))),
                    ButtonSegment(value: _View.day, label: Text(tr('Day'))),
                    ButtonSegment(value: _View.week, label: Text(tr('Week'))),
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
                if (provider.isLoading && (provider.appointments.isEmpty || _view != _View.list))
                  LinearProgressIndicator(color: context.brandColor)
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
                else if (provider.appointments.isEmpty)
                  SizedBox(
                    height: 360,
                    child: EmptyState(
                      title: tr('No appointments'),
                      subtitle: tr('Schedule an appointment for this day to see it here.'),
                      icon: Icons.event_busy_rounded,
                    ),
                  )
                else
                  for (final appointment in provider.appointments)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.s),
                      child: _AppointmentCard(
                        appointment: appointment,
                        onActionComplete: _loadAppointments,
                        onOpen: () async {
                          await context.push('/appointment/${appointment.id}');
                          if (mounted) await _loadAppointments();
                        },
                      ),
                    ),
              ],
            ),
          );
          // The calendar uses all the width there is.
          return _view == _View.list ? PageWidth(page) : page;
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

  /// The list behind this screen shows the advance too.
  Future<void> _refreshLists() => _provider.reload();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(title: Text(tr('Appointment'))),
      body: whenLoaded(() {
        final appointment = _appointment;
        if (appointment == null) {
          return EmptyState(
            title: tr('Appointment Not Found'),
            subtitle: tr('It may have been deleted.'),
            icon: Icons.event_busy_rounded,
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              AppFormatters.formatDate(DateTime.parse(appointment.appointmentDate)),
              style: context.text.row.copyWith(color: context.brandColor),
            ),
            const SizedBox(height: 8),
            _AppointmentCard(appointment: appointment, onActionComplete: () async {}),
            const SizedBox(height: AppSpace.xl),
            if (appointment.bookingId case final booking?)
              AppCard(divided: true, children: [
                AppRow(
                  leading: Icon(Icons.celebration_rounded, color: context.colors.textSecondary),
                  title: tr('Part of a Bridal Booking'),
                  subtitle: tr('Its payments are on the booking'),
                  onTap: () => context.push('/bridal-booking/$booking'),
                ),
              ])
            else
              AdvanceSection(appointment: appointment, onChanged: _refreshLists),
          ],
        );
      }),
      bottomNavigationBar: _appointment?.status == AppointmentStatus.pending
          ? BottomActionBar(
              button: ElevatedButton(
                onPressed: () =>
                    context.push('/new-visit?fromAppointmentId=${_appointment!.id}'),
                child: Text(tr('Start the Bill')),
              ),
            )
          : null,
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
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.xs),
      children: [Row(
        children: [
          IconButton(
            tooltip: tr('Previous'),
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: InkWell(
              onTap: onPickDate,
              borderRadius: BorderRadius.circular(AppRadius.medium),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Text(
                      lastDate != null
                          ? tr('Week')
                          : isToday
                              ? tr('Today')
                              : AppFormatters.formatDayMonth(selectedDate),
                      style: context.text.labelStrong,
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        lastDate == null
                            ? AppFormatters.formatDate(selectedDate)
                            : '${AppFormatters.formatDayMonth(firstDate)} - ${AppFormatters.formatDate(lastDate!)}',
                        style: context.text.heading,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: tr('Next'),
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      )],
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
          final label = status == null ? tr('All') : status.label;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(label),
              selected: selected,
              onSelected: (_) => onChanged(status),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  final Appointment appointment;
  final Future<void> Function() onActionComplete;

  /// Null on the appointment's own screen.
  final VoidCallback? onOpen;

  const _AppointmentCard({
    required this.appointment,
    required this.onActionComplete,
    this.onOpen,
  });

  bool get _canEdit => appointment.status == AppointmentStatus.pending;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.m, AppSpace.xs, AppSpace.m),
      onTap: onOpen,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(appointment.startTime, style: context.text.heading),
                  if (appointment.endTime != null)
                    Text(appointment.endTime!, style: context.text.label),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(appointment.customerName ?? tr('Customer #{customerId}',
                      {'customerId': appointment.customerId}),
                      style: context.text.heading),
                  if (appointment.eventName != null)
                    Text(appointment.eventName!, style: context.text.labelStrong),
                  Text(
                    appointment.services.isEmpty
                        ? appointment.serviceNameSnapshot
                        : appointment.services.map((s) => s.label).join(', '),
                    style: context.text.body,
                  ),
                  if ((appointment.customerPhone ?? '').isNotEmpty)
                    Text(appointment.customerPhone!, style: context.text.label),
                  if (appointment.advance > 0)
                    Text(tr('{advance} paid in advance',
                        {'advance': AppFormatters.formatCurrency(appointment.advance)}),
                        style: context.text.label.copyWith(color: context.colors.success)),
                  if ((appointment.notes ?? '').trim().isNotEmpty)
                    Text(appointment.notes!.trim(), style: context.text.label),
                  const SizedBox(height: AppSpace.xs),
                  AppointmentStatusBadge(status: appointment.status),
                ],
              ),
            ),
          if (_canEdit)
            PopupMenuButton<String>(
              tooltip: tr('More for this appointment'),
              icon: Icon(Icons.more_vert_rounded, color: context.colors.textSecondary),
              onSelected: (value) => _handleAction(context, value),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'confirm',
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.chat_rounded),
                    title: Text(tr('Send Confirmation')),
                  ),
                ),
                PopupMenuItem(
                  value: 'complete',
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.check_circle_rounded),
                    title: Text(tr('Mark as Completed')),
                  ),
                ),
                PopupMenuItem(
                  value: 'notAttended',
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.person_off_rounded),
                    title: Text(tr('Mark as Missed')),
                  ),
                ),
                PopupMenuItem(
                  value: 'cancel',
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.event_busy_rounded),
                    title: Text(tr('Cancel Appointment')),
                  ),
                ),
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.edit_rounded),
                    title: Text(tr('Edit')),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.delete_outline_rounded),
                    title: Text(tr('Delete')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _handleAction(BuildContext context, String value) async {
    final provider = context.read<AppointmentProvider>();
    final messenger = ScaffoldMessenger.of(context);
    await trySave(context, () async {
      if (value == 'edit') {
        await context.push('/appointment/${appointment.id}/edit');
      } else if (value == 'confirm') {
        await sendConfirmation(context, [appointment]);
      } else if (value == 'complete') {
        // Nothing changes until the bill is saved.
        if (context.mounted) {
          context.push('/new-visit?fromAppointmentId=${appointment.id}');
        }
      } else if (value == 'notAttended') {
        final id = appointment.id!;
        await provider.markNotAttended(id);
        if (appointment.advance > 0) {
          // Taking it back after the advance was settled would lose the advance.
          if (context.mounted) await askSettleAdvance(context, appointment);
          await provider.reload();
        } else {
          messenger.say(tr('Marked as missed'), undo: () => provider.undoNotAttended(id));
        }
      } else if (value == 'cancel') {
        final later = await provider.getLaterInSeries(appointment);
        if (!context.mounted) return;
        final all = later.isNotEmpty
            ? await askIncludeLater(context, title: tr('Cancel Appointment?'), later: later.length)
            : await ConfirmDialog.show(
                context,
                title: tr('Cancel Appointment?'),
                message: tr('This appointment will be marked as cancelled.'),
                confirmLabel: tr('Cancel Appointment'),
                confirmColor: context.colors.error,
              )
                ? false
                : null;
        if (all == null) return;
        await provider.cancelAppointments([
          appointment.id!,
          if (all) ...later.map((a) => a.id!),
        ]);
        messenger.say(all ? tr('{later} appointments cancelled',
            {'later': later.length + 1}) : tr('Appointment cancelled'));
        for (final a in [appointment, if (all) ...later]) {
          if (a.advance > 0 && context.mounted) await askSettleAdvance(context, a);
        }
        await provider.reload();
        if (context.mounted) await offerFreedTimes(context, [appointment, if (all) ...later]);
      } else if (value == 'delete') {
        final later = await provider.getLaterInSeries(appointment);
        if (!context.mounted) return;
        final all = later.isNotEmpty
            ? await askIncludeLater(context, title: tr('Delete Appointment?'), later: later.length)
            : await ConfirmDialog.show(
                context,
                title: tr('Delete Appointment?'),
                message: tr('This only works for appointments without a bill.'),
                confirmLabel: tr('Delete'),
                confirmColor: context.colors.error,
              )
                ? false
                : null;
        if (all == null) return;
        await provider.deleteAppointments([
          appointment.id!,
          if (all) ...later.map((a) => a.id!),
        ]);
        messenger.say(all ? tr('{later} appointments deleted',
            {'later': later.length + 1}) : tr('Appointment deleted'));
        if (context.mounted) await offerFreedTimes(context, [appointment, if (all) ...later]);
      }
      await onActionComplete();
    }, failure: tr('The appointment could not be updated. Please try again.'));
  }
}
