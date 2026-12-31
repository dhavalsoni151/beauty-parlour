import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/brand.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/phone_service.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/design.dart';

/// Shows a message to check, change and share. Nothing is sent by itself: the
/// customer's WhatsApp chat opens with the message typed in. Without a full
/// phone number or WhatsApp, the phone's share sheet opens instead.
class WhatsAppShare {
  WhatsAppShare._();

  /// Shows [message], with the parlour's message footer added, and shares it if
  /// the user goes on. [phone] is the customer it is for, if it is for one.
  /// [footer] replaces the details that usually end a message. Returns false if
  /// they cancelled here or in the share sheet.
  static Future<bool> previewAndSend(
    BuildContext context, {
    required String title,
    required String message,
    String? phone,
    String? subject,
    String? cancelLabel,
    Set<ContactDetail>? footer,
  }) async {
    final settings = context.read<SettingsProvider>();
    subject ??= settings.brand.name;
    final text = await showMessageSheet(context,
        title: title, message: message, cancelLabel: cancelLabel, footer: footer);
    if (text == null || text.isEmpty) return false;
    return send(text, settings: settings, phone: phone, subject: subject);
  }

  /// Shares [text], which the user has already checked.
  static Future<bool> send(String text,
      {required SettingsProvider settings, String? phone, String? subject}) async {
    if (await PhoneService().sendOnWhatsApp(phone,
        business: settings.usesWhatsAppBusiness, text: text)) {
      return true;
    }
    final result = await SharePlus.instance.share(ShareParams(text: text, subject: subject));
    return result.status != ShareResultStatus.dismissed;
  }
}

/// Shows [message], with the parlour's message footer added, for the user to
/// change. Returns the text to share, or null if they closed the sheet.
/// [onCancel] runs when they tap [cancelLabel], before the sheet closes.
Future<String?> showMessageSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required String message,
  String? sendLabel,
  String? cancelLabel,
  VoidCallback? onCancel,
  Set<ContactDetail>? footer,
}) {
  final text =
      context.read<SettingsProvider>().brand.copyWith(footer: footer).withFooter(message);
  return showAppSheet<String>(
    context,
    title: title,
    builder: (_) => _MessageSheet(
      subtitle: subtitle,
      message: text,
      sendLabel: sendLabel ?? tr('Share on WhatsApp'),
      cancelLabel: cancelLabel ?? tr('Cancel'),
      onCancel: onCancel,
    ),
  );
}

class _MessageSheet extends StatefulWidget {
  final String? subtitle;
  final String message;
  final String sendLabel;
  final String cancelLabel;
  final VoidCallback? onCancel;

  const _MessageSheet({
    required this.subtitle,
    required this.message,
    required this.sendLabel,
    required this.cancelLabel,
    required this.onCancel,
  });

  @override
  State<_MessageSheet> createState() => _MessageSheetState();
}

class _MessageSheetState extends State<_MessageSheet> {
  late final _text = TextEditingController(text: widget.message);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.subtitle != null) ...[
            Text(widget.subtitle!, style: context.text.body),
            const SizedBox(height: AppSpace.m),
          ],
          TextField(
            controller: _text,
            minLines: 5,
            maxLines: 12,
            decoration: InputDecoration(labelText: tr('Message'), alignLabelWithHint: true),
          ),
          const SizedBox(height: AppSpace.s),
          Text(tr('You can change the message. Nothing is sent until you press Send in WhatsApp.'),
              style: context.text.label),
          const SizedBox(height: AppSpace.l),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, _text.text.trim()),
            icon: const Icon(Icons.chat_rounded, size: 20),
            label: Text(widget.sendLabel),
          ),
          const SizedBox(height: AppSpace.xs),
          TextButton(
            onPressed: () {
              widget.onCancel?.call();
              Navigator.pop(context);
            },
            child: Text(widget.cancelLabel),
          ),
        ],
      );
}
