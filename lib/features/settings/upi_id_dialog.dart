import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/upi.dart';
import '../../shared/widgets/load_and_save.dart';

/// Lets the user set the UPI ID that payment codes are made for.
Future<void> showUpiIdDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _UpiIdDialog());

class _UpiIdDialog extends StatefulWidget {
  const _UpiIdDialog();

  @override
  State<_UpiIdDialog> createState() => _UpiIdDialogState();
}

class _UpiIdDialogState extends State<_UpiIdDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _settings = context.read<SettingsProvider>();
  late final _id = TextEditingController(text: _settings.upiId);

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('UPI ID')),
        scrollable: true,
        content: Form(
          key: _formKey,
          child: TextFormField(
            controller: _id,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: tr('UPI ID'),
              hintText: 'name@bank',
              helperText: tr('Copy it from your UPI app. Money goes to this ID, so pay a small amount '
                  'to it once to be sure it is yours. Leave it empty to use the uploaded image.'),
              helperMaxLines: 6,
              errorMaxLines: 2,
            ),
            validator: (text) {
              final id = (text ?? '').trim();
              return id.isEmpty || isUpiId(id) ? null : tr('A UPI ID looks like name@bank');
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          DialogSaveButton(
            label: tr('Save'),
            onSave: () async {
              if (!_formKey.currentState!.validate()) return false;
              await _settings.updateSetting('upi_id', _id.text.trim());
              return true;
            },
          ),
        ],
      );
}
