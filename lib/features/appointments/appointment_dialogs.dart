import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/appointment_models.dart';
import '../../core/models/message_template.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/formatters.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/load_and_save.dart';

/// Asks whether a change to a repeat booking is also for the [later] ones.
/// Null when the user went back.
Future<bool?> askIncludeLater(BuildContext context, {required String title, required int later}) =>
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(later == 1
            ? tr('This is a repeat booking with 1 later appointment.')
            : tr('This is a repeat booking with {later} later appointments.', {'later': later})),
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Go Back'))),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Only This One'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(tr('This and Later Ones'))),
        ],
      ),
    );

/// The confirmation for [appointments], which differ only in their dates.
String confirmationMessage(String template, List<Appointment> appointments, String parlourName) {
  final first = appointments.first;
  return MessageTemplate.fill(template, {
    'customer_name': first.customerName ?? '',
    'appointment_date': [
      for (final a in appointments) AppFormatters.formatDate(DateTime.parse(a.appointmentDate)),
    ].join(', '),
    'appointment_time':
        AppFormatters.format('h:mm a', DateTime.parse('${first.appointmentDate}T${first.startTime}')),
    'services': first.services.isEmpty
        ? first.serviceNameSnapshot
        : first.services.map((s) => s.serviceNameSnapshot).join(', '),
    'parlour_name': parlourName,
  });
}

/// Shows an editable confirmation for the user to send. Nothing is sent
/// without them. A failure is reported here, because the booking is saved.
Future<void> sendConfirmation(BuildContext context, List<Appointment> appointments) async {
  final settings = context.read<SettingsProvider>();
  final messenger = ScaffoldMessenger.of(context);
  try {
    await WhatsAppShare.previewAndSend(
      context,
      title: tr('Send Confirmation?'),
      cancelLabel: tr('Not Now'),
      message: confirmationMessage(settings.messageTemplate(MessageTemplate.appointment),
          appointments, settings.parlourName),
      phone: appointments.first.customerPhone,
    );
  } catch (e) {
    debugPrint('Sharing a confirmation failed: $e');
    messenger.say(tr('The message could not be shared. Please try again.'));
  }
}
