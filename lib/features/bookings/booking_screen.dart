import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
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
      title: tr('Receive Payment'),
      message: tr('For the {booking} booking of {customer}. It counts as collected '
          'today and is taken off the bills of its events.', {'booking': booking.name, 'customer': booking.customerName}),
      confirm: tr('Receive'),
      askMethod: true,
      noteLabel: tr('Note (Optional)'),
      upiNote: '${booking.name} booking',
    );
    if (money == null || !mounted) return;
    await _change(
      () => _dao.addBookingMoney(widget.id, money.amount, money.method,
          note: money.note.isEmpty ? null : money.note),
      tr('{amount} received', {'amount': AppFormatters.formatCurrency(money.amount)}),
    );
  }

  Future<void> _settle() async {
    await askSettle(context, _money!, note: tr('Left of the {booking} booking',
        {'booking': _booking!.name}));
    if (mounted) await loadData(_load);
  }

  Future<void> _cancelEvents() async {
    final ids = [
      for (final e in _events) if (e.status == AppointmentStatus.pending) e.id!,
    ];
    final confirmed = await ConfirmDialog.show(
      context,
      title: tr('Cancel This Booking?'),
      message: ids.length == 1
          ? tr('Its event still to come will be cancelled. Bills already made stay.')
          : tr('All {count} events still to come will be cancelled. Bills already made stay.',
              {'count': ids.length}),
      confirmLabel: tr('Cancel Booking'),
      confirmColor: context.colors.error,
    );
    if (!confirmed || !mounted) return;
    final appointments = context.read<AppointmentProvider>();
    await _change(() => appointments.cancelAppointments(ids), tr('Booking cancelled'));
    if (mounted && (_money?.balance ?? 0) >= 1) await _settle();
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: tr('Delete Booking?'),
      message: tr('It has no events and no payments.'),
      confirmLabel: tr('Delete'),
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
        title: Text(tr('Bridal Booking')),
        actions: [
          if (isReady && booking != null)
            PopupMenuButton<void>(
              tooltip: tr('More for this booking'),
              itemBuilder: (_) => [
                PopupMenuItem(
                    onTap: () => _open('/bridal-booking/${widget.id}/edit'),
                    child: Text(tr('Edit'))),
                if (held >= 1)
                  PopupMenuItem(onTap: _settle, child: Text(tr('Settle What Is Left'))),
                if (booking.pending > 0)
                  PopupMenuItem(onTap: _cancelEvents, child: Text(tr('Cancel Booking'))),
                if (booking.events == 0 && _money == null)
                  PopupMenuItem(onTap: _delete, child: Text(tr('Delete'))),
              ],
            ),
        ],
      ),
      bottomNavigationBar: !isReady || booking == null
          ? null
          : BottomActionBar(
              label: tr('Still to pay'),
              value: AppFormatters.formatCurrency(booking.stillToPay),
              button: ElevatedButton(onPressed: _receive, child: Text(tr('Receive Payment'))),
            ),
      body: whenLoaded(() {
        if (booking == null) {
          return EmptyState(
            title: tr('Booking Not Found'),
            subtitle: tr('It may have been deleted.'),
            icon: Icons.celebration_rounded,
          );
        }
        return ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
          AppCard(children: [
            Text(booking.name, style: context.text.body),
            Text(booking.customerName ?? tr('Unknown'), style: context.text.title),
            if (booking.notes != null) Text(booking.notes!, style: context.text.label),
            const SizedBox(height: AppSpace.m),
            Figures([
              (tr('Agreed'), AppFormatters.formatCurrency(booking.agreed)),
              (tr('Received'), AppFormatters.formatCurrency(booking.received)),
              (tr('Still to pay'), AppFormatters.formatCurrency(booking.stillToPay)),
            ]),
          ]),
          if (held >= 1 && booking.pending == 0) ...[
            const SizedBox(height: AppSpace.m),
            Notice(
              tr('{held} is still held, and no event is to come.',
                  {'held': AppFormatters.formatCurrency(held)}),
              tone: NoticeTone.warning,
              action: TextButton(onPressed: _settle, child: Text(tr('Settle'))),
            ),
          ],
          const SizedBox(height: AppSpace.xl),
          SectionHeader(title: tr('Events')),
          const SizedBox(height: AppSpace.s),
          if (_events.isNotEmpty) ...[
            AppCard(divided: true, children: [for (final e in _events) _eventRow(e)]),
            const SizedBox(height: AppSpace.m),
          ],
          OutlinedButton.icon(
            onPressed: () => _open('/appointment/new?bookingId=${widget.id}'),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: Text(tr('Add Event')),
          ),
          const SizedBox(height: AppSpace.xl),
          SectionHeader(title: tr('Payments')),
          const SizedBox(height: AppSpace.s),
          if (_history.isEmpty)
            Text(tr('Nothing was received in advance yet.'), style: context.text.body)
          else
            PrepaidHistory(
              _history,
              onCancel: (id, reason) =>
                  _change(() => _dao.cancelEntry(id, reason), tr('Entry cancelled')),
              onOpenBill: (id) => _open('/visit/$id'),
            ),
        ]);
      }),
    );
  }

  Widget _eventRow(Appointment event) => AppRow(
        title: event.eventName ?? tr('Event'),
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
