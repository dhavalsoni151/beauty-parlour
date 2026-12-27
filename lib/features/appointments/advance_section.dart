import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/database.dart';
import '../../core/models/appointment_models.dart';
import '../../core/models/prepaid.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/bill_dialogs.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/prepaid_history.dart';

/// Asks what to do with the advance of an [appointment] that won't happen. It
/// can also be decided later, on the appointment's screen.
Future<void> askSettleAdvance(BuildContext context, Appointment appointment) async {
  final advance = await PrepaidDao().getAdvance(appointment.id!);
  if (advance == null || !context.mounted) return;
  await askSettle(context, advance,
      note: 'Advance for ${AppFormatters.formatDate(DateTime.parse(appointment.appointmentDate))}');
}

/// Asks what to do with all that is left of [advance]. Its history says [note].
Future<void> askSettle(BuildContext context, Prepaid advance, {required String note}) async {
  if (advance.balance < 1) return;
  final messenger = ScaffoldMessenger.of(context);
  final name = advance.customerName ?? 'the customer';
  final amount = AppFormatters.formatCurrency(advance.balance);

  final choice = await showAppSheet<PrepaidEntryType>(
    context,
    title: 'What happens to the $amount advance?',
    builder: (sheet) => AppCard(divided: true, children: [
      for (final (type, title, subtitle) in [
        (PrepaidEntryType.moved, 'Keep as Credit', 'For the next bill of $name'),
        (PrepaidEntryType.refunded, 'Give It Back', 'Taken off today\'s collected money'),
        (PrepaidEntryType.kept, 'Keep It', 'The parlour keeps the money'),
      ])
        AppRow(title: title, subtitle: subtitle, onTap: () => Navigator.pop(sheet, type)),
    ]),
  );
  if (choice == null || !context.mounted) return;

  final dao = PrepaidDao();
  final (Future<void> Function() save, String done) action;
  switch (choice) {
    case PrepaidEntryType.refunded:
      final money = await askMoney(
        context,
        title: 'Give the Advance Back',
        message: 'How is it returned to $name?',
        confirm: 'Give Back',
        initial: advance.balance,
        max: advance.balance,
        askMethod: true,
      );
      if (money == null) return;
      action = (
        () => dao.refund(advance.id!, money.amount, money.method, note),
        '${AppFormatters.formatCurrency(money.amount)} given back',
      );
    case PrepaidEntryType.kept:
      action = (() => dao.keep(advance.id!, note), '$amount kept by the parlour');
    default:
      action = (() => dao.moveToCredit(advance.id!, note), '$amount is now credit of $name');
  }
  if (!context.mounted) return;
  if (await trySave(context, action.$1)) messenger.say(action.$2);
}

/// The advance of an appointment: what is left of it, and how it got there.
class AdvanceSection extends StatefulWidget {
  final Appointment appointment;
  final Future<void> Function() onChanged;
  const AdvanceSection({super.key, required this.appointment, required this.onChanged});

  @override
  State<AdvanceSection> createState() => _AdvanceSectionState();
}

class _AdvanceSectionState extends State<AdvanceSection> {
  final _dao = PrepaidDao();
  Prepaid? _advance;
  List<PrepaidLine> _history = const [];

  bool get _isBooked => widget.appointment.status == AppointmentStatus.pending;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AdvanceSection old) {
    super.didUpdateWidget(old);
    _load();
  }

  Future<void> _load() async {
    try {
      final advance = await _dao.getAdvance(widget.appointment.id!);
      final history = advance == null ? const <PrepaidLine>[] : await _dao.getHistory(advance.id!);
      if (!mounted) return;
      setState(() {
        _advance = advance;
        _history = history;
      });
    } catch (e) {
      debugPrint('Loading an advance failed: $e');
      if (mounted) showMessage(context, 'The advance could not be loaded.');
    }
  }

  Future<void> _change(Future<void> Function() save, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await trySave(context, save)) return;
    feelSaved();
    messenger.say(done);
    await widget.onChanged();
    await _load();
  }

  Future<void> _take() async {
    final money = await askMoney(
      context,
      title: 'Take an Advance',
      message: 'It counts as collected today and is taken off the bill later.',
      confirm: 'Take',
      askMethod: true,
      noteLabel: 'Note (Optional)',
      upiNote: 'Advance',
    );
    if (money == null || !mounted) return;
    await _change(
      () => _dao.addAdvance(widget.appointment.id!, money.amount, money.method,
          note: money.note.isEmpty ? null : money.note),
      '${AppFormatters.formatCurrency(money.amount)} advance taken',
    );
  }

  Future<void> _settle() async {
    await askSettleAdvance(context, widget.appointment);
    await widget.onChanged();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final left = _advance?.balance ?? 0;
    if (!_isBooked && _history.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Advance'),
        const SizedBox(height: AppSpace.s),
        if (!_isBooked && left >= 1) ...[
          Notice(
            '${AppFormatters.formatCurrency(left)} is still held for this appointment.',
            tone: NoticeTone.warning,
            action: TextButton(onPressed: _settle, child: const Text('Settle')),
          ),
          const SizedBox(height: AppSpace.m),
        ],
        if (_history.isNotEmpty) ...[
          PrepaidHistory(
            _history,
            onCancel: (id, reason) => _change(() => _dao.cancelEntry(id, reason), 'Entry cancelled'),
            onOpenBill: (id) => context.push('/visit/$id'),
          ),
          const SizedBox(height: AppSpace.m),
        ],
        if (_isBooked)
          ButtonRow([
            OutlinedButton(onPressed: _take, child: const Text('Take an Advance')),
            if (left >= 1) OutlinedButton(onPressed: _settle, child: const Text('Settle')),
          ]),
      ],
    );
  }
}
