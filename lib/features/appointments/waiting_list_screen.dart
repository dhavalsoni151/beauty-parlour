import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/appointment_models.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/waiting_entry.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/customer_dialogs.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';

String _dates(WaitingEntry e) {
  final from = AppFormatters.formatDate(DateTime.parse(e.fromDate));
  return e.fromDate == e.toDate
      ? from
      : tr('{from} to {dateTime}',
          {'from': from, 'dateTime': AppFormatters.formatDate(DateTime.parse(e.toDate))});
}

/// Opens a new appointment filled in from [entry]. Once it is saved, the
/// customer is no longer waiting.
Future<void> bookWaiting(BuildContext context, WaitingEntry entry,
    {required String date, int? minutes}) async {
  final booked = await context.push<bool>('/appointment/new?waitingId=${entry.id}&date=$date'
      '${minutes == null ? '' : '&time=$minutes'}');
  if (booked != true) return;
  try {
    await WaitingListDao().delete(entry.id!);
  } catch (e) {
    debugPrint('Removing a booked customer from the waiting list failed: $e');
    if (!context.mounted) return;
    showMessage(context, tr('{customer} is booked but still on the waiting list. '
            'Please remove them there.', {'customer': entry.customerName}));
  }
}

/// Offers the times of the [freed] appointments to customers waiting for those
/// dates. Shows nothing when no one is, or the times have passed.
Future<void> offerFreedTimes(BuildContext context, List<Appointment> freed) async {
  final now = DateTime.now();
  final coming = freed
      .where((a) => DateTime.parse('${a.appointmentDate}T${a.startTime}').isAfter(now))
      .toList();
  if (coming.isEmpty) return;
  final List<(WaitingEntry, Appointment)> matches;
  try {
    matches = [
      for (final e in await WaitingListDao().getAll())
        if (e.match(coming) case final Appointment a) (e, a),
    ];
  } catch (e) {
    // The appointment is already cancelled, so this is only a missed offer.
    debugPrint('Looking for waiting customers failed: $e');
    return;
  }
  if (matches.isEmpty || !context.mounted) return;
  final chosen = await showDialog<(WaitingEntry, Appointment)>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Someone Is Waiting')),
      content: SizedBox(
        width: 400,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(tr('Tap a customer to book them into the freed time.')),
            for (final (entry, a) in matches)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(entry.customerName),
                subtitle: Text('${entry.serviceNames}\n'
                    '${AppFormatters.formatDate(DateTime.parse(a.appointmentDate))}, ${a.startTime}'),
                onTap: () => Navigator.pop(ctx, (entry, a)),
              ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Not Now')))],
    ),
  );
  if (chosen == null || !context.mounted) return;
  final (entry, a) = chosen;
  await bookWaiting(context, entry, date: a.appointmentDate, minutes: a.startMinutes);
}

class WaitingListScreen extends StatefulWidget {
  const WaitingListScreen({super.key});

  @override
  State<WaitingListScreen> createState() => _WaitingListScreenState();
}

class _WaitingListScreenState extends State<WaitingListScreen> with LoadsData {
  List<WaitingEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => loadData(() async => _entries = await WaitingListDao().getAll());

  Future<void> _edit([WaitingEntry? entry]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog.fullscreen(child: _WaitingForm(entry)),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _book(WaitingEntry entry) async {
    final today = isoDate(DateTime.now());
    await bookWaiting(context, entry, date: entry.wants(today) ? today : entry.fromDate);
    if (mounted) await _load();
  }

  Future<void> _remove(WaitingEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await trySave(context, () => WaitingListDao().delete(entry.id!))) return;
    messenger.say(tr('{customer} is off the waiting list',
        {'customer': entry.customerName}), undo: () async {
      await WaitingListDao().save(entry, isRemoved: true);
      if (mounted) await _load();
    });
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final today = isoDate(DateTime.now());
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(title: Text(tr('Waiting List'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _edit,
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('Add Customer')),
      ),
      body: whenLoaded(() => _entries.isEmpty
          ? EmptyState(
              title: tr('Nobody Is Waiting'),
              subtitle: tr('Add a customer who wants a day that is full. '
                  'They are suggested when an appointment is cancelled.'),
              icon: Icons.hourglass_empty_rounded,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                for (final e in _entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.s),
                    child: AppCard(
                      padding: EdgeInsets.zero,
                      onTap: () => _edit(e),
                      children: [
                        AppRow(
                          title: e.customerName,
                          subtitle: [
                            e.serviceNames,
                            e.toDate.compareTo(today) < 0
                                  ? tr('{dates} (passed)', {'dates': _dates(e)})
                                  : _dates(e),
                            if (e.notes.isNotEmpty) e.notes,
                          ].join('\n'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(onPressed: () => _book(e), child: Text(tr('Book'))),
                              PopupMenuButton<VoidCallback>(
              tooltip: tr('More for {customer}', {'customer': e.customerName}),
                                onSelected: (action) => action(),
                                itemBuilder: (_) => [
                                  PopupMenuItem(value: () => _edit(e), child: Text(tr('Edit'))),
                                  PopupMenuItem(value: () => _remove(e), child: Text(tr('Remove'))),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            )),
    );
  }
}

class _WaitingForm extends StatefulWidget {
  final WaitingEntry? entry;
  const _WaitingForm(this.entry);

  @override
  State<_WaitingForm> createState() => _WaitingFormState();
}

class _WaitingFormState extends State<_WaitingForm> with LoadsData {
  late final _notes = TextEditingController(text: widget.entry?.notes);
  late final Map<int, String> _chosen = {...?widget.entry?.services};
  late int? _customerId = widget.entry?.customerId;
  late String? _customerName = widget.entry?.customerName;
  late DateTimeRange? _range = widget.entry == null
      ? null
      : DateTimeRange(
          start: DateTime.parse(widget.entry!.fromDate), end: DateTime.parse(widget.entry!.toDate));
  List<Customer> _customers = [];
  Map<String, Map<int, String>> _services = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final customers = context.read<CustomerProvider>();
    // Loading tells the provider's listeners, which can't happen while building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) loadData(() => _load(customers));
    });
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load(CustomerProvider customers) async {
    await customers.loadCustomers();
    customers.throwIfLoadFailed();
    _customers = customers.allCustomers;
    final services = <String, Map<int, String>>{};
    for (final s in await ServiceDao().getServices()) {
      services.putIfAbsent(s.categoryName ?? '', () => {})[s.id!] = s.name;
    }
    // A chosen service may have been deactivated since.
    final known = {for (final group in services.values) ...group};
    for (final MapEntry(:key, :value) in _chosen.entries) {
      if (!known.containsKey(key)) services.putIfAbsent(tr('No Longer Active'), () => {})[key] = value;
    }
    _services = services;
  }

  Future<void> _pickDates() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final start = _range?.start;
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _range,
      firstDate: start != null && start.isBefore(now) ? start : now,
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null && mounted) setState(() => _range = picked);
  }

  Future<void> _save() async {
    final missing = _customerId == null
        ? tr('Please choose a customer.')
        : _chosen.isEmpty
            ? tr('Please choose at least one service.')
            : _range == null
                ? tr('Please choose the dates that suit them.')
                : null;
    if (missing != null) {
      showMessage(context, missing);
      return;
    }
    setState(() => _isSaving = true);
    final saved = await trySave(context, () async {
      await WaitingListDao().save(WaitingEntry(
        id: widget.entry?.id,
        customerId: _customerId!,
        fromDate: isoDate(_range!.start),
        toDate: isoDate(_range!.end),
        notes: _notes.text.trim(),
        createdDate: widget.entry?.createdDate ?? DateTime.now().toIso8601String(),
        services: _chosen,
      ));
    });
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (saved) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(title: Text(widget.entry == null ? tr('Add to Waiting List') : tr('Edit Waiting'))),
      body: whenLoaded(() => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(divided: true, children: [
                AppRow(
                  leading: Icon(Icons.person_outline_rounded, color: context.colors.textSecondary),
                  title: tr('Customer'),
                  subtitle: _customerName ?? tr('Choose a customer'),
                  onTap: () async {
                    final c = await showChooseCustomerDialog(context, _customers,
                        title: tr('Choose Customer'));
                    if (c == null || !mounted) return;
                    setState(() {
                      _customerId = c.id;
                      _customerName = c.name;
                    });
                  },
                ),
                AppRow(
                  leading: Icon(Icons.date_range_rounded, color: context.colors.textSecondary),
                  title: tr('Preferred Dates'),
                  subtitle: _range == null
                      ? tr('Choose the first and last date')
                      : tr('{start} to '
                          '{end}', {'start': AppFormatters.formatDate(_range!.start), 'end': AppFormatters.formatDate(_range!.end)}),
                  onTap: _pickDates,
                ),
              ]),
              const SizedBox(height: 16),
              if (_services.isEmpty) Text(tr('Add a service first, under Services.')),
              for (final MapEntry(key: category, value: services) in _services.entries) ...[
                Text(category, style: context.text.heading),
                const SizedBox(height: AppSpace.s),
                Wrap(
                  spacing: AppSpace.s,
                  runSpacing: AppSpace.s,
                  children: [
                    for (final MapEntry(key: id, value: name) in services.entries)
                      FilterChip(
                        label: Text(name),
                        selected: _chosen.containsKey(id),
                        onSelected: (on) =>
                            setState(() => on ? _chosen[id] = name : _chosen.remove(id)),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _notes,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                    labelText: tr('Notes (Optional)'), hintText: tr('Such as mornings only')),
              ),
            ],
          )),
      bottomNavigationBar: BottomActionBar(
        button: ElevatedButton(
          onPressed: _isSaving || isLoading || loadFailed ? null : _save,
          child: Text(_isSaving ? tr('Saving...') : tr('Save')),
        ),
      ),
    );
  }
}
