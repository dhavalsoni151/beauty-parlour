import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/models/birthday.dart';
import '../../core/models/message_template.dart';
import '../../core/models/reminder_models.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/message_template_dialog.dart';

/// Home screen card for greeting customers on or just before their birthday.
class BirthdaysCard extends StatefulWidget {
  const BirthdaysCard({super.key});

  @override
  State<BirthdaysCard> createState() => _BirthdaysCardState();
}

class _BirthdaysCardState extends State<BirthdaysCard> with LoadsData {
  List<Birthday> _birthdays = const [];

  @override
  void initState() {
    super.initState();
    loadData(_fetch);
  }

  Future<void> _fetch() async {
    _birthdays = Birthday.upcoming(
      await CustomerDao().getAll(),
      await ReminderDao().lastSent(ReminderType.birthday),
      now: DateTime.now(),
    );
  }

  Future<void> _greet(Birthday birthday) async {
    final settings = context.read<SettingsProvider>();
    var shared = false;
    await trySave(context, () async {
      shared = await WhatsAppShare.previewAndSend(
        context,
        title: 'Birthday — ${birthday.customer.name}',
        message: birthday.message(
          settings.messageTemplate(MessageTemplate.birthday),
          parlourName: settings.parlourName,
          offer: settings.birthdayOffer,
          offerDays: settings.birthdayOfferDays,
        ),
      );
    }, failure: 'The message could not be shared. Please try again.');
    if (!shared || !mounted) return;
    final recorded = await trySave(
      context,
      () => ReminderDao().insertReminder(Reminder(
        customerId: birthday.customer.id!,
        reminderDate: DateTime.now().toIso8601String(),
        status: ReminderStatus.opened,
        type: ReminderType.birthday,
        reason: 'Birthday message',
      )),
      failure: 'The message was shared, but this could not be recorded.',
    );
    if (recorded && mounted) loadData(_fetch);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cake_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Birthdays',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              ),
              IconButton(
                icon: const Icon(Icons.edit_note_rounded),
                tooltip: 'Edit birthday message',
                onPressed: () => showMessageTemplateDialog(context, MessageTemplate.birthday),
              ),
            ],
          ),
          if (loadFailed)
            RetryRow(onRetry: retryLoad)
          else if (isLoading)
            const Center(child: CircularProgressIndicator())
          else if (_birthdays.isEmpty)
            const Text(
              'No one to greet in the next ${Birthday.daysAhead} days.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            )
          else
            for (final birthday in _birthdays)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(birthday.customer.name,
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary)),
                        Text(birthday.when,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _greet(birthday),
                    icon: const Icon(Icons.chat_rounded, size: 16),
                    label: const Text('Greet'),
                  ),
                ],
              ),
        ],
      ),
    );
  }
}
