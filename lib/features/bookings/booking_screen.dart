import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/models/appointment_models.dart';
import '../../core/models/booking.dart';
import '../../core/models/prepaid.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/bill_dialogs.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/prepaid_history.dart';
import '../appointments/advance_section.dart';

/// A bridal booking: its events, what was agreed and what was paid.
class BookingScreen extends StatefulWidget {
  final int id;
  const BookingScreen({super.key, required this.id});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> with LoadsData {
  final _dao = PrepaidDao();
  Booking? _booking;
  List<Appointment> _events = const [];
  Prepaid? _money;
  List<PrepaidLine> _history = const [];

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async {
    _booking = await BookingDao().get(widget.id);
    _events = await AppointmentDao().getAll(bookingId: widget.id);
    _money = await _dao.getBookingMoney(widget.id);
    _history = _money == null ? const [] : await _dao.getHistory(_money!.id!);
  }

  Future<void> _change(Future<void> Function() save, String done) =>
      saveAndReload(save, done, _load);

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await loadData(_load);
  }

  Future<void> _receive() async {
    final booking = _booking!;
    final money = await askMoney(
      context,
      title: 'Receive Payment',
      message: 'For the ${booking.name} booking of ${booking.customerName}. It counts as collected '
          'today and is taken off the bills of its events.',
      confirm: 'Receive',
      askMethod: true,
      noteLabel: 'Note (Optional)',
      upiNote: '${booking.name} booking',
    );
    if (money == null || !mounted) return;
    await _change(
      () => _dao.addBookingMoney(widget.id, money.amount, money.method,
          note: money.note.isEmpty ? null : money.note),
      '${AppFormatters.formatCurrency(money.amount)} received',
    );
  }

  Future<void> _settle() async {
    await askSettle(context, _money!, note: 'Left of the ${_booking!.name} booking');
    if (mounted) await loadData(_load);
  }

  Future<void> _cancelEvents() async {
    final ids = [
      for (final e in _events) if (e.status == AppointmentStatus.pending) e.id!,
    ];
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Cancel This Booking?',
      message: '${ids.length == 1 ? 'Its event' : 'All ${ids.length} events'} still to come will be '
          'cancelled. Bills already made stay.',
      confirmLabel: 'Cancel Booking',
      confirmColor: context.colors.error,
    );
    if (!confirmed || !mounted) return;
    final appointments = context.read<AppointmentProvider>();
    await _change(() => appointments.cancelAppointments(ids), 'Booking cancelled');
    if (mounted && (_money?.balance ?? 0) >= 1) await _settle();
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Delete Booking?',
      message: 'It has no events and no payments.',
      confirmLabel: 'Delete',
      confirmColor: context.colors.error,
    );
    if (!confirmed || !mounted) return;
    if (await trySave(context, () => BookingDao().delete(widget.id)) && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    final held = _money?.balance ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bridal Booking'),
        actions: [
          if (isReady && booking != null)
            PopupMenuButton<void>(
              tooltip: 'More for this booking',
              itemBuilder: (_) => [
                PopupMenuItem(
                    onTap: () => _open('/bridal-booking/${widget.id}/edit'),
                    child: const Text('Edit')),
                if (held >= 1)
                  PopupMenuItem(onTap: _settle, child: const Text('Settle What Is Left')),
                if (booking.pending > 0)
                  PopupMenuItem(onTap: _cancelEvents, child: const Text('Cancel Booking')),
                if (booking.events == 0 && _money == null)
                  PopupMenuItem(onTap: _delete, child: const Text('Delete')),
              ],
            ),
        ],
      ),
      bottomNavigationBar: !isReady || booking == null
          ? null
          : BottomActionBar(
              label: 'Still to pay',
              value: AppFormatters.formatCurrency(booking.stillToPay),
              button: ElevatedButton(onPressed: _receive, child: const Text('Receive Payment')),
            ),
      body: whenLoaded(() {
        if (booking == null) {
          return const EmptyState(
            title: 'Booking Not Found',
            subtitle: 'It may have been deleted.',
            icon: Icons.celebration_rounded,
          );
        }
        return ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
          AppCard(children: [
            Text(booking.name, style: context.text.body),
            Text(booking.customerName ?? 'Unknown', style: context.text.title),
            if (booking.notes != null) Text(booking.notes!, style: context.text.label),
            const SizedBox(height: AppSpace.m),
            Figures([
              ('Agreed', AppFormatters.formatCurrency(booking.agreed)),
              ('Received', AppFormatters.formatCurrency(booking.received)),
              ('Still to pay', AppFormatters.formatCurrency(booking.stillToPay)),
            ]),
          ]),
          if (held >= 1 && booking.pending == 0) ...[
            const SizedBox(height: AppSpace.m),
            Notice(
              '${AppFormatters.formatCurrency(held)} is still held, and no event is to come.',
              tone: NoticeTone.warning,
              action: TextButton(onPressed: _settle, child: const Text('Settle')),
            ),
          ],
          const SizedBox(height: AppSpace.xl),
          const SectionHeader(title: 'Events'),
          const SizedBox(height: AppSpace.s),
          if (_events.isNotEmpty) ...[
            AppCard(divided: true, children: [for (final e in _events) _eventRow(e)]),
            const SizedBox(height: AppSpace.m),
          ],
          OutlinedButton.icon(
            onPressed: () => _open('/appointment/new?bookingId=${widget.id}'),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Add Event'),
          ),
          const SizedBox(height: AppSpace.xl),
          const SectionHeader(title: 'Payments'),
          const SizedBox(height: AppSpace.s),
          if (_history.isEmpty)
            Text('Nothing was received in advance yet.', style: context.text.body)
          else
            PrepaidHistory(
              _history,
              onCancel: (id, reason) =>
                  _change(() => _dao.cancelEntry(id, reason), 'Entry cancelled'),
              onOpenBill: (id) => _open('/visit/$id'),
            ),
        ]);
      }),
    );
  }

  Widget _eventRow(Appointment event) => AppRow(
        title: event.eventName ?? 'Event',
        subtitle: [
          '${AppFormatters.formatDate(DateTime.parse(event.appointmentDate))}, ${event.startTime}',
          event.services.map((s) => s.serviceNameSnapshot).join(', '),
        ].join('\n'),
        trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(AppFormatters.formatCurrency(event.services.fold(0, (sum, s) => sum + s.total)),
              style: context.text.row),
          AppointmentStatusBadge(status: event.status),
        ]),
        onTap: () =>
            _open(event.visitId == null ? '/appointment/${event.id}' : '/visit/${event.visitId}'),
      );
}
