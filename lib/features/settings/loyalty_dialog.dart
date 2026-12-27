import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/bill_math.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';

/// Lets the user set how much of each bill becomes a reward.
Future<void> showLoyaltyDialog(BuildContext context) {
  final settings = context.read<SettingsProvider>();
  final formKey = GlobalKey<FormState>();
  var text = plainNumber(settings.loyaltyPercent ?? 2);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Reward Size')),
      scrollable: true,
      content: Form(
        key: formKey,
        child: TextFormField(
          initialValue: text,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [percentInputFormatter],
          decoration: InputDecoration(
            labelText: tr('Share of Each Bill'),
            suffixText: '%',
            helperText: tr('For new bills. Rewards already earned stay as they are.'),
            helperMaxLines: 3,
          ),
          validator: (v) => (double.tryParse(v!) ?? 0) <= 0 ? tr('Enter a number above 0') : null,
          onChanged: (v) => text = v,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Back'))),
        DialogSaveButton(
          label: tr('Save'),
          onSave: () async {
            if (!formKey.currentState!.validate()) return false;
            await settings.setLoyaltyPercent(double.parse(text));
            return true;
          },
        ),
      ],
    ),
  );
}
