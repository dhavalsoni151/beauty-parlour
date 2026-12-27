import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/booking.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

/// A bridal booking in a list: when its next event is, and what is still to pay.
class BookingRow extends StatelessWidget {
  final Booking booking;
  final bool showCustomer;
  final VoidCallback onTap;
  const BookingRow(this.booking, {super.key, this.showCustomer = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final b = booking;
    return AppRow(
      title: showCustomer ? '${b.customerName ?? tr('Unknown')}, ${b.name}' : tr('{b} booking',
          {'b': b.name}),
      subtitle: [
        if (b.nextDate case final next?)
          tr('Next event {dateTime}', {'dateTime': AppFormatters.formatDate(DateTime.parse(next))})
        else
          b.events == 0 ? tr('No events yet') : tr('No more events'),
        if (b.pending > 0) b.pending == 1 ? tr('1 event to come') : tr('{pending} events to come',
            {'pending': b.pending}),
      ].join('\n'),
      trailing: b.stillToPay >= 1
          ? Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(AppFormatters.formatCurrency(b.stillToPay), style: context.text.row),
              Text(tr('Still to pay'), style: context.text.label),
            ])
          : null,
      onTap: onTap,
    );
  }
}

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> with LoadsData {
  List<Booking> _bookings = const [];

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async => _bookings = await BookingDao().getAll();

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await loadData(_load);
  }

  List<Widget> _section(String title, List<Booking> bookings) => [
        if (bookings.isNotEmpty) ...[
          SectionHeader(title: title),
          const SizedBox(height: AppSpace.s),
          AppCard(divided: true, children: [
            for (final b in bookings)
              BookingRow(b, showCustomer: true, onTap: () => _open('/bridal-booking/${b.id}')),
          ]),
          const SizedBox(height: AppSpace.xl),
        ],
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Bridal Bookings'))),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _open('/bridal-booking/new'),
          icon: const Icon(Icons.add_rounded),
          label: Text(tr('New Booking')),
        ),
        body: whenLoaded(() => _bookings.isEmpty
            ? EmptyState(
                title: tr('No Bridal Bookings'),
                subtitle: tr('Keep all the events of a wedding, their price and the payments in '
                    'one place.'),
                icon: Icons.celebration_rounded,
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.l, AppSpace.l, 96),
                children: [
                  ..._section(tr('Open'), [for (final b in _bookings) if (b.isOpen) b]),
                  ..._section(tr('Finished'), [for (final b in _bookings) if (!b.isOpen) b]),
                ],
              )),
      );
}
