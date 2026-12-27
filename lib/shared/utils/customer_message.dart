import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/reminder_models.dart';
import '../widgets/load_and_save.dart';
import 'whatsapp_share.dart';

/// Shows [message] for the user to edit and share, then records it in the
/// customer's reminder history. Returns whether it was shared and recorded.
Future<bool> shareAndRecord(
  BuildContext context, {
  required Customer customer,
  required String title,
  required String message,
  required ReminderType type,
  required String reason,
}) async {
  var shared = false;
  await trySave(context, () async {
    shared = await WhatsAppShare.previewAndSend(context,
        title: title, message: message, phone: customer.phone);
  }, failure: tr('The message could not be shared. Please try again.'));
  if (!shared || !context.mounted) return false;
  return trySave(
    context,
    () => ReminderDao().insertReminder(Reminder(
      customerId: customer.id!,
      reminderDate: DateTime.now().toIso8601String(),
      status: ReminderStatus.opened,
      type: type,
      reason: reason,
    )),
    failure: tr('The message was shared, but this could not be recorded.'),
  );
}
