import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/message_template.dart';
import '../../core/providers/settings_provider.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/message_template_dialog.dart';

/// Lets the user set the link customers are sent to for a review.
Future<void> showReviewLinkDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _ReviewLinkDialog());

class _ReviewLinkDialog extends StatefulWidget {
  const _ReviewLinkDialog();

  @override
  State<_ReviewLinkDialog> createState() => _ReviewLinkDialogState();
}

class _ReviewLinkDialogState extends State<_ReviewLinkDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _settings = context.read<SettingsProvider>();
  late final _link = TextEditingController(text: _settings.reviewLink);

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  String? _validate(String? text) {
    final link = (text ?? '').trim();
    if (link.isEmpty) return null; // turns review requests off
    final uri = Uri.tryParse(link);
    return uri != null && uri.scheme == 'https' && uri.host.contains('.')
        ? null
        : tr('Paste the full link, starting with https://');
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Google Review Link')),
        content: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _link,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: tr('Link'),
                    hintText: 'https://g.page/r/...',
                    helperText: tr('Copy it from your Google Business Profile, under Ask for reviews. '
                        'Leave it empty to stop asking.'),
                    helperMaxLines: 4,
                    errorMaxLines: 2,
                  ),
                  validator: _validate,
                ),
                TextButton(
                  onPressed: () => showMessageTemplateDialog(context, MessageTemplate.review),
                  child: Text(tr('Edit the Message')),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          DialogSaveButton(
            label: tr('Save'),
            onSave: () async {
              if (!_formKey.currentState!.validate()) return false;
              await _settings.updateSetting('review_link', _link.text.trim());
              return true;
            },
          ),
        ],
      );
}
