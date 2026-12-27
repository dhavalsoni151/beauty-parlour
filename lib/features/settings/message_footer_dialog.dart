import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/brand.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/load_and_save.dart';

/// Lets the user choose which contact details end every shared message.
Future<void> showMessageFooterDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _MessageFooterDialog());

class _MessageFooterDialog extends StatefulWidget {
  const _MessageFooterDialog();

  @override
  State<_MessageFooterDialog> createState() => _MessageFooterDialogState();
}

class _MessageFooterDialogState extends State<_MessageFooterDialog> {
  late final _settings = context.read<SettingsProvider>();
  late final _brand = _settings.brand;
  late final _chosen = {..._brand.footer};

  @override
  Widget build(BuildContext context) {
    final preview = _brand.footerLines(_chosen).join('\n');
    return AlertDialog(
      title: Text(tr('Message Footer')),
      content: SizedBox(
        width: 400,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              tr('Added to the end of bills, price lists, reminders and other messages.'),
              style: context.text.body,
            ),
            for (final detail in ContactDetail.values)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(detail.label),
                subtitle: Text(
                  _brand.contact(detail).isEmpty ? tr('Not filled in yet') : _brand.contact(detail),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                value: _chosen.contains(detail),
                onChanged: _brand.contact(detail).isEmpty && !_chosen.contains(detail)
                    ? null
                    : (on) =>
                          setState(() => on! ? _chosen.add(detail) : _chosen.remove(detail)),
              ),
            if (preview.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: context.colors.background, borderRadius: BorderRadius.circular(AppRadius.medium)),
                child: Text(preview, style: context.text.body.copyWith(color: context.colors.textPrimary)),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        DialogSaveButton(
          label: tr('Save'),
          onSave: () async {
            await _settings.updateSetting(
                Brand.footerKey, [for (final d in _chosen) d.name].join(','));
            return true;
          },
        ),
      ],
    );
  }
}
