import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/message_template.dart';
import '../../core/models/reminder_models.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/utils/customer_message.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/message_template_dialog.dart';

/// Sends a festival or season message to customers, one at a time.
class CampaignsScreen extends StatefulWidget {
  const CampaignsScreen({super.key});

  @override
  State<CampaignsScreen> createState() => _CampaignsScreenState();
}

class _CampaignsScreenState extends State<CampaignsScreen> with LoadsData {
  /// A message sent within this time counts as sent for this year's festival.
  static const _sameFestival = Duration(days: 90);

  MessageTemplate _campaign = MessageTemplate.campaigns.first;
  List<Customer> _customers = [];
  Map<int, DateTime> _sent = {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
    // For their groups.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CustomerProvider>().loadCustomers();
    });
  }

  Future<void> _load() => loadData(() async {
        final since = DateTime.now().subtract(_sameFestival);
        final sent = await ReminderDao().lastSent(ReminderType.campaign, reason: _campaign.recordedAs);
        _sent = {
          for (final MapEntry(:key, :value) in sent.entries)
            if (value.isAfter(since)) key: value,
        };
        final active = [for (final c in await CustomerDao().getAll()) if (c.isActive) c];
        // Those still to be sent the message come first.
        _customers = [
          ...active.where((c) => !_sent.containsKey(c.id)),
          ...active.where((c) => _sent.containsKey(c.id)),
        ];
      });

  Future<void> _send(Customer customer) async {
    final settings = context.read<SettingsProvider>();
    final done = await shareAndRecord(
      context,
      customer: customer,
      title: '${_campaign.title} — ${customer.name}',
      message: MessageTemplate.fill(settings.messageTemplate(_campaign), {
        'customer_name': customer.name,
        'parlour_name': settings.parlourName,
      }),
      type: ReminderType.campaign,
      reason: _campaign.recordedAs,
    );
    if (done && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.toLowerCase();
    final shown = [
      for (final c in _customers)
        if (c.name.toLowerCase().contains(query) || (c.phone ?? '').contains(query)) c,
    ];
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        title: Text(tr('Festival Messages')),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note_rounded),
            tooltip: tr('Edit this message'),
            onPressed: () => showMessageTemplateDialog(context, _campaign),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                DropdownButtonFormField<MessageTemplate>(
                  isExpanded: true,
                  initialValue: _campaign,
                  decoration: InputDecoration(labelText: tr('Message')),
                  items: [
                    for (final t in MessageTemplate.campaigns)
                      DropdownMenuItem(value: t, child: Text(t.title)),
                  ],
                  onChanged: (t) {
                    _campaign = t!;
                    _load();
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  decoration: InputDecoration(
                      hintText: tr('Search by name or phone'),
                      prefixIcon: const Icon(Icons.search_rounded)),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: whenLoaded(() => shown.isEmpty
                ? EmptyState(
                    title: tr('No Customers Found'),
                    subtitle: tr('Your active customers are listed here. Add one, or change the search.'),
                    icon: Icons.people_outline_rounded,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: shown.length,
                    itemBuilder: (context, i) {
                      final c = shown[i];
                      final sent = _sent[c.id];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(c.name),
                          subtitle: Text(sent != null
                              ? tr('Sent on {sent}', {'sent': AppFormatters.formatDate(sent)})
                              : [
                                  if ((c.phone ?? '').isEmpty) tr('No phone number'),
                                  ?context.watch<CustomerProvider>().detailsOf(c),
                                ].join(' • ')),
                          trailing: TextButton(
                            onPressed: () => _send(c),
                            child: Text(sent == null ? tr('Send') : tr('Send Again')),
                          ),
                        ),
                      );
                    },
                  )),
          ),
        ],
      ),
    );
  }
}
