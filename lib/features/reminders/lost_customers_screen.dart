import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/lost_customer.dart';
import '../../core/models/message_template.dart';
import '../../core/models/reminder_models.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/utils/customer_message.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/message_template_dialog.dart';
import '../../shared/widgets/design.dart';

/// Customers who used to come regularly and have stopped, to message one at a
/// time.
class LostCustomersScreen extends StatefulWidget {
  const LostCustomersScreen({super.key});

  @override
  State<LostCustomersScreen> createState() => _LostCustomersScreenState();
}

class _LostCustomersScreenState extends State<LostCustomersScreen> with LoadsData {
  static const _template = MessageTemplate.missedYou;

  List<LostCustomer> _customers = [];
  Map<int, DateTime> _sent = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => loadData(() async {
        final customers = await ReminderDao().findLostRegulars();
        _sent = await ReminderDao().lastSent(ReminderType.comeBack);
        _customers = customers;
      });

  Future<void> _send(LostCustomer lost) async {
    final settings = context.read<SettingsProvider>();
    final done = await shareAndRecord(
      context,
      customer: Customer(id: lost.id, name: lost.name, phone: lost.phone, createdDate: ''),
      title: '${_template.title} — ${lost.name}',
      message: MessageTemplate.fill(settings.messageTemplate(_template), {
        'customer_name': lost.name,
        'last_visit_date': AppFormatters.formatDate(lost.lastVisit),
        'parlour_name': settings.parlourName,
      }),
      type: ReminderType.comeBack,
      reason: _template.recordedAs,
    );
    if (done && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(
          title: Text(tr('Lost Regular Customers')),
          actions: [
            IconButton(
              icon: const Icon(Icons.edit_note_rounded),
              tooltip: tr('Edit this message'),
              onPressed: () => showMessageTemplateDialog(context, _template),
            ),
          ],
        ),
        body: whenLoaded(() => ListView(
              padding: const EdgeInsets.all(16),
              children: _customers.isEmpty
                  ? [
                      EmptyState(
                        title: tr('No Lost Customers'),
                        subtitle: tr('Customers with a regular pattern who stop coming are listed here.'),
                        icon: Icons.favorite_rounded,
                      ),
                    ]
                  : [
                      Text(
                        tr('They came regularly, but have been away for more than twice their usual '
                        'time. Those with an appointment booked are left out.'),
                        style: context.text.body,
                      ),
                      const SizedBox(height: 12),
                      for (final c in _customers) _tile(c),
                    ],
            )),
      );

  Widget _tile(LostCustomer c) {
    final sent = _sent[c.id];
    // A message sent before the last visit has done its work.
    final waiting = sent != null && sent.isAfter(c.lastVisit);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: () => context.push('/customer/${c.id}/profile'),
        children: [
          AppRow(
            title: c.name,
            subtitle: [
              c.usualGap == 1
                ? tr('Usually every day, {visitDays} visits', {'visitDays': c.visitDays})
                : tr('Usually every {usualGap} days, {visitDays} visits',
                    {'usualGap': c.usualGap, 'visitDays': c.visitDays}),
              tr('Last came on {lastVisit}', {'lastVisit': AppFormatters.formatDate(c.lastVisit)}),
              if ((c.phone ?? '').isEmpty) tr('No phone number'),
              if (waiting) tr('Message sent on {sent}', {'sent': AppFormatters.formatDate(sent)}),
            ].join('\n'),
            trailing: TextButton(
              onPressed: () => _send(c),
              child: Text(waiting ? tr('Send Again') : tr('Send')),
            ),
          ),
        ],
      ),
    );
  }
}
