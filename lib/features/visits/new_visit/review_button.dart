import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/database/database.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/models/customer_models.dart';
import '../../../core/models/message_template.dart';
import '../../../core/models/reminder_models.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../shared/utils/customer_message.dart';

/// Asks [customer] for a Google review. It shows only when the parlour has set
/// its review link and the customer was never asked.
class ReviewButton extends StatefulWidget {
  final Customer customer;
  const ReviewButton({super.key, required this.customer});

  @override
  State<ReviewButton> createState() => _ReviewButtonState();
}

class _ReviewButtonState extends State<ReviewButton> {
  bool _canAsk = false;

  @override
  void initState() {
    super.initState();
    if (context.read<SettingsProvider>().reviewLink.isNotEmpty) _check();
  }

  Future<void> _check() async {
    try {
      final asked = await ReminderDao().lastSent(ReminderType.review);
      if (mounted) setState(() => _canAsk = !asked.containsKey(widget.customer.id));
    } catch (e) {
      debugPrint('Checking for an earlier review request failed: $e'); // not offered
    }
  }

  Future<void> _ask() async {
    final settings = context.read<SettingsProvider>();
    final done = await shareAndRecord(
      context,
      customer: widget.customer,
      title: tr('Ask for a Review'),
      message: MessageTemplate.fill(settings.messageTemplate(MessageTemplate.review), {
        'customer_name': widget.customer.name,
        'review_link': settings.reviewLink,
        'parlour_name': settings.parlourName,
      }),
      type: ReminderType.review,
      reason: 'Google review request',
    );
    if (done && mounted) setState(() => _canAsk = false);
  }

  @override
  Widget build(BuildContext context) => _canAsk
      ? Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _ask,
              icon: const Icon(Icons.star_rounded),
              label: Text(tr('Ask for a Review')),
            ),
          ),
        )
      : const SizedBox.shrink();
}
