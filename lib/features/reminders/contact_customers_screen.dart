import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/reminder_models.dart';
import '../../core/providers/reminder_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/load_and_save.dart';
import 'birthdays_card.dart';
import '../../shared/widgets/design.dart';

/// Everyone worth a message today: customers due for a visit, those who came
/// on this date last month, and birthdays. Opened from the home screen.
class ContactCustomersScreen extends StatelessWidget {
  const ContactCustomersScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Customers to Contact'))),
        body: ListView(
          padding: const EdgeInsets.all(AppSpace.l),
          children: const [
            _CustomerRemindersCard(),
            SizedBox(height: AppSpace.l),
            BirthdaysCard(),
            SizedBox(height: AppSpace.l),
            _MonthlyAnniversaryRemindersCard(),
          ],
        ),
      );
}

/// How many customers the Reminders
/// screen lists and for which services, and how many last visited 25, 60
/// and 90 days ago or more.
class _CustomerRemindersCard extends StatefulWidget {
  const _CustomerRemindersCard();

  @override
  State<_CustomerRemindersCard> createState() => _CustomerRemindersCardState();
}

class _CustomerRemindersCardState extends State<_CustomerRemindersCard> with LoadsData {
  static const _periods = [25, 60, 90];

  Map<int, int> _counts = {};
  int _dueNow = 0;

  /// How many customers are due for each service, most first.
  List<MapEntry<String, int>> _dueServices = [];

  @override
  void initState() {
    super.initState();
    loadData(_fetch);
  }

  Future<void> _fetch() async {
    final provider = context.read<ReminderProvider>();
    _counts = await ReminderDao().getDueCounts(_periods);
    final due = await provider.findDueNow();
    _dueNow = due.length;
    final services = <String, int>{};
    for (final name in due.expand((c) => c.dueServices.map((s) => s.name).toSet())) {
      services[name] = (services[name] ?? 0) + 1;
    }
    _dueServices = services.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(divided: true, children: [
      Padding(
        padding: const EdgeInsets.all(AppSpace.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Not Visited for a While'), style: context.text.heading),
            const SizedBox(height: AppSpace.m),
            if (loadFailed)
              RetryRow(onRetry: retryLoad)
            else
              Figures([
                (tr('Due Now'), '$_dueNow'),
                for (final days in _periods) (tr('{days}+ days',
                    {'days': days}), '${_counts[days] ?? 0}'),
              ]),
            if (!loadFailed && _dueServices.isNotEmpty) ...[
              const SizedBox(height: AppSpace.m),
              Text(
                tr('Due for: {dueServices}',
                    {'dueServices': _dueServices.take(5).map((s) => '${s.key} (${s.value})').join(', ')}),
                style: context.text.label,
              ),
            ],
          ],
        ),
      ),
      AppRow(title: tr('View Reminders'), onTap: () => context.push('/reminders')),
    ]);
  }
}

/// Customers whose latest visit was on this same calendar
/// date, one month ago (the "monthly anniversary" reminder). Lets the user
/// send a WhatsApp reminder from here.
class _MonthlyAnniversaryRemindersCard extends StatefulWidget {
  const _MonthlyAnniversaryRemindersCard();

  @override
  State<_MonthlyAnniversaryRemindersCard> createState() =>
      _MonthlyAnniversaryRemindersCardState();
}

class _MonthlyAnniversaryRemindersCardState
    extends State<_MonthlyAnniversaryRemindersCard> with LoadsData {
  List<ReminderCandidate> _candidates = const [];

  @override
  void initState() {
    super.initState();
    loadData(_fetch);
  }

  Future<void> _fetch() async {
    final candidates = await ReminderDao().findMonthlyAnniversaryCandidates();
    _candidates = await ReminderDao().attachServices(candidates);
  }

  Future<void> _sendReminder(ReminderCandidate c) async {
    final provider = context.read<ReminderProvider>();
    final settings = context.read<SettingsProvider>();
    if (!await trySave(context, () => provider.recordActivity(c, ReminderStatus.previewed))) return;
    if (!mounted) return;
    final message = provider.renderMessage(c, settings: settings);
    await WhatsAppShare.previewAndSend(
      context,
      title: tr('Message for {customer}', {'customer': c.customer.name}),
      message: message,
      phone: c.customer.phone,
      subject: tr('Reminder'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(children: [
      Text(tr('Came on This Date Last Month'), style: context.text.heading),
      if (loadFailed)
        RetryRow(onRetry: retryLoad)
      else if (!isReady)
        const LoadingRows(count: 2)
      else if (_candidates.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s),
          child: Text(tr('Nobody visited on this date last month.'), style: context.text.body),
        )
      else
        for (final c in _candidates)
          Row(
            children: [
              Expanded(child: Text(c.customer.name, style: context.text.row)),
              TextButton.icon(
                onPressed: () => _sendReminder(c),
                icon: const Icon(Icons.chat_rounded, size: 18),
                label: Text(tr('WhatsApp')),
              ),
            ],
          ),
    ]);
  }
}
