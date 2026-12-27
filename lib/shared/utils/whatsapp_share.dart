import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/l10n.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/design.dart';

/// Shows a message to check, change and share. Nothing is sent by itself: the
/// phone's share sheet opens, which includes WhatsApp.
class WhatsAppShare {
  WhatsAppShare._();

  /// Shows [message], with the parlour's message footer added, and shares it if
  /// the user goes on. Returns false if they cancelled here or in the share
  /// sheet.
  static Future<bool> previewAndSend(
    BuildContext context, {
    required String title,
    required String message,
    String? subject,
    String? cancelLabel,
  }) async {
    subject ??= context.read<SettingsProvider>().brand.name;
    final text =
        await showMessageSheet(context, title: title, message: message, cancelLabel: cancelLabel);
    if (text == null || text.isEmpty) return false;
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
}) {
  final text = context.read<SettingsProvider>().brand.withFooter(message);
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
