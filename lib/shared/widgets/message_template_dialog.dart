import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/message_template.dart';
import '../../core/providers/settings_provider.dart';
import 'load_and_save.dart';

/// Lets the user reword [template], and set the offer in birthday messages.
Future<void> showMessageTemplateDialog(BuildContext context, MessageTemplate template) =>
    showDialog<void>(context: context, builder: (_) => _MessageTemplateDialog(template));

class _MessageTemplateDialog extends StatefulWidget {
  final MessageTemplate template;
  const _MessageTemplateDialog(this.template);

  @override
  State<_MessageTemplateDialog> createState() => _MessageTemplateDialogState();
}

class _MessageTemplateDialogState extends State<_MessageTemplateDialog> {
  late final _settings = context.read<SettingsProvider>();
  late final _text = TextEditingController(text: _settings.messageTemplate(widget.template));
  late final _offer = TextEditingController(text: _settings.birthdayOffer);
  late final _offerDays =
      TextEditingController(text: _settings.birthdayOfferDays?.toString() ?? '');

  bool get _hasOffer => widget.template == MessageTemplate.birthday;

  @override
  void dispose() {
    _text.dispose();
    _offer.dispose();
    _offerDays.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final template = widget.template;
    return AlertDialog(
      title: Text(template.title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_hasOffer) ...[
                TextField(
                  controller: _offer,
                  decoration: InputDecoration(
                    labelText: tr('Offer (Optional)'),
                    hintText: tr('20% off any facial'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _offerDays,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  decoration: InputDecoration(
                    labelText: tr('Offer Valid For (Optional)'),
                    helperText: tr('Counted from the birthday'),
                    suffixText: 'days',
                  ),
                ),
                const SizedBox(height: 16),
              ],
              TextField(
                controller: _text,
                minLines: 6,
                maxLines: null,
                decoration: InputDecoration(
                  labelText: tr('Message'),
                  helperText: tr('Filled in for you: {variables}',
                      {'variables': template.variables.map((v) => '{$v}').join(' ')}),
                  helperMaxLines: 4,
                  alignLabelWithHint: true,
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => _text.text = template.standardText,
                  child: Text(tr('Use Standard Message')),
                ),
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
            await _settings.setMessageTemplate(template, _text.text);
            if (_hasOffer) {
              await _settings.setBirthdayOffer(_offer.text, int.tryParse(_offerDays.text));
            }
            return true;
          },
        ),
      ],
    );
  }
}
