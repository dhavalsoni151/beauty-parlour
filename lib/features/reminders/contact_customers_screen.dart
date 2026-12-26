import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/models/reminder_models.dart';
import '../../core/providers/reminder_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/load_and_save.dart';
import 'birthdays_card.dart';

/// Everyone worth a message today: customers due for a visit, those who came
/// on this date last month, and birthdays. Opened from the home screen.
class ContactCustomersScreen extends StatelessWidget {
  const ContactCustomersScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Customers to Contact')),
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
    _counts = await ReminderDao().getDueCounts(const [25, 60, 90]);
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
    final c25 = _counts[25] ?? 0;
    final c60 = _counts[60] ?? 0;
    final c90 = _counts[90] ?? 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.notifications_active_rounded, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Customer Reminders',
                    style: AppText.heading),
              ),
              TextButton(
                onPressed: () => context.push('/reminders'),
                child: const Text('View Reminders'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (loadFailed)
            RetryRow(onRetry: retryLoad)
          else Row(
            children: [
              Expanded(child: _reminderBucket('Due Now', '$_dueNow', AppColors.textSecondary)),
              const SizedBox(width: 8),
              Expanded(child: _reminderBucket('Last 25+ Days', '$c25', context.brandColor)),
              const SizedBox(width: 8),
              Expanded(child: _reminderBucket('Last 60+ Days', '$c60', AppColors.warning)),
              const SizedBox(width: 8),
              Expanded(child: _reminderBucket('Last 90+ Days', '$c90', AppColors.error)),
            ],
          ),
          if (!loadFailed && _dueServices.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Due for: ${_dueServices.take(5).map((s) => '${s.key} (${s.value})').join(', ')}',
                  style: AppText.label,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _reminderBucket(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Column(
        children: [
          Text(value, style: AppText.title.copyWith(color: color)),
          const SizedBox(height: 4),
          Text(label,
              textAlign: TextAlign.center,
              style: AppText.label),
        ],
      ),
    );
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
      title: 'Monthly Reminder — ${c.customer.name}',
      message: message,
      subject: 'Reminder',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_repeat_rounded, color: context.brandColor),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Monthly Reminders (Same Date Last Month)',
                    style: AppText.heading),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (loadFailed)
            RetryRow(onRetry: retryLoad)
          else if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_candidates.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No customers visited on this date last month.',
                style: AppText.body,
              ),
            )
          else
            ..._candidates.map((c) => Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.customer.name,
                                style: AppText.row),
                            if (c.lastVisitDate != null)
                              Text('Last visit: ${AppFormatters.formatDate(c.lastVisitDate!)}',
                                  style: AppText.label),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _sendReminder(c),
                        icon: const Icon(Icons.chat_rounded, size: 16),
                        label: const Text('WhatsApp'),
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }
}
