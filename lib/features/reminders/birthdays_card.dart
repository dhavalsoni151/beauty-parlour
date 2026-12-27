import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/birthday.dart';
import '../../core/models/message_template.dart';
import '../../core/models/reminder_models.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/utils/customer_message.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/message_template_dialog.dart';
import '../../shared/widgets/design.dart';

/// Card for greeting customers on or just before their birthday.
class BirthdaysCard extends StatefulWidget {
  /// The card is loaded again whenever this is another object.
  final Object? loadedWith;
  const BirthdaysCard({super.key, this.loadedWith});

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

  @override
  void didUpdateWidget(BirthdaysCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.loadedWith, widget.loadedWith)) loadData(_fetch);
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
    final done = await shareAndRecord(
      context,
      customer: birthday.customer,
      title: tr('Birthday — {customer}', {'customer': birthday.customer.name}),
      message: birthday.message(
        settings.messageTemplate(MessageTemplate.birthday),
        parlourName: settings.parlourName,
        offer: settings.birthdayOffer,
        offerDays: settings.birthdayOfferDays,
      ),
      type: ReminderType.birthday,
      reason: MessageTemplate.birthday.recordedAs,
    );
    if (done && mounted) loadData(_fetch);
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr('Birthdays'),
                    style: context.text.heading),
              ),
              IconButton(
                icon: const Icon(Icons.edit_note_rounded),
                tooltip: tr('Edit birthday message'),
                onPressed: () => showMessageTemplateDialog(context, MessageTemplate.birthday),
              ),
            ],
          ),
          if (loadFailed)
            RetryRow(onRetry: retryLoad)
          else if (!isReady)
            const LoadingRows(count: 2)
          else if (_birthdays.isEmpty)
            Text(
              tr('No one to greet in the next {daysAhead} days.',
                  {'daysAhead': Birthday.daysAhead}),
              style: context.text.body,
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
                            style: context.text.row),
                        Text(birthday.when,
                            style: context.text.label),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _greet(birthday),
                    icon: const Icon(Icons.chat_rounded, size: 18),
                    label: Text(tr('Greet')),
                  ),
                ],
              ),
        ],
    );
  }
}
