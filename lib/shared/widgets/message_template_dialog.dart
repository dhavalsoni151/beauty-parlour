import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/message_template.dart';
import '../../core/providers/settings_provider.dart';
import 'load_and_save.dart';

/// Lets the user reword [template].
Future<void> showMessageTemplateDialog(BuildContext context, MessageTemplate template) =>
    showDialog<void>(context: context, builder: (_) => _MessageTemplateDialog(template));

class _MessageTemplateDialog extends StatefulWidget {
  final MessageTemplate template;
  const _MessageTemplateDialog(this.template);

  @override
  State<_MessageTemplateDialog> createState() => _MessageTemplateDialogState();
}

class _MessageTemplateDialogState extends State<_MessageTemplateDialog> {
  late final _text = TextEditingController(
      text: context.read<SettingsProvider>().messageTemplate(widget.template));

  @override
  void dispose() {
    _text.dispose();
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
              TextField(
                controller: _text,
                minLines: 6,
                maxLines: null,
                decoration: InputDecoration(
                  labelText: 'Message',
                  helperText: 'Filled in for you: ${template.variables.map((v) => '{$v}').join(' ')}',
                  helperMaxLines: 4,
                  alignLabelWithHint: true,
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => _text.text = template.standardText,
                  child: const Text('Use Standard Message'),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        DialogSaveButton(
          label: 'Save',
          onSave: () async {
            await context.read<SettingsProvider>().setMessageTemplate(template, _text.text);
            return true;
          },
        ),
      ],
    );
  }
}
