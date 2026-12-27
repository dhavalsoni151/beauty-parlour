import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/message_template.dart';
import '../../core/models/reminder_models.dart';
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
  }

  Future<void> _load() => loadData(() async {
        final since = DateTime.now().subtract(_sameFestival);
        final sent = await ReminderDao().lastSent(ReminderType.campaign, reason: _campaign.title);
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
      reason: _campaign.title,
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
        title: const Text('Festival Messages'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note_rounded),
            tooltip: 'Edit this message',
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
                  decoration: const InputDecoration(labelText: 'Message'),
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
                  decoration: const InputDecoration(
                      hintText: 'Search by name or phone',
                      prefixIcon: Icon(Icons.search_rounded)),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: whenLoaded(() => shown.isEmpty
                ? const EmptyState(
                    title: 'No Customers Found',
                    subtitle: 'Your active customers are listed here. Add one, or change the search.',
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
                              ? 'Sent on ${AppFormatters.formatDate(sent)}'
                              : (c.phone ?? '').isEmpty
                                  ? 'No phone number'
                                  : c.phone!),
                          trailing: TextButton(
                            onPressed: () => _send(c),
                            child: Text(sent == null ? 'Send' : 'Send Again'),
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
