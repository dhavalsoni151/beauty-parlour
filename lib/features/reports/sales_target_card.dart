import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';

/// This month's net sales against the monthly target, or a way to set one.
class SalesTargetCard extends StatelessWidget {
  final double sales;
  final DateTime? now;
  const SalesTargetCard({super.key, required this.sales, this.now});

  @override
  Widget build(BuildContext context) {
    final target = context.watch<SettingsProvider>().monthlyTarget;
    void edit() =>
        showDialog<void>(context: context, builder: (_) => const _SalesTargetDialog());
    if (target == null) {
      return OutlinedButton.icon(
        onPressed: edit,
        icon: const Icon(Icons.flag_rounded, size: 18),
        label: Text(tr('Set a Monthly Sales Target')),
      );
    }
    final reached = sales >= target;
    final color = reached ? context.colors.success : context.brandColor;
    return AppCard(
        children: [
          Row(
            children: [
              Icon(Icons.flag_rounded, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(tr('Sales Target'),
                    style: context.text.heading),
              ),
              // Rounded down, so 100% is shown only once it is reached.
              Text('${(sales / target * 100).floor()}%',
                  style: context.text.heading.copyWith(color: color)),
              IconButton(
                icon: const Icon(Icons.edit_rounded, size: 20),
                tooltip: tr('Change sales target'),
                onPressed: edit,
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.small),
            child: LinearProgressIndicator(
              value: (sales / target).clamp(0.0, 1.0),
              minHeight: 8,
              color: color,
              backgroundColor: context.brandTint,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr('{sales} of {target}',
                {'sales': AppFormatters.formatCurrency(sales), 'target': AppFormatters.formatCurrency(target)}),
            style: context.text.row,
          ),
          Text(reached ? tr('Target reached. Well done!') : _toGo(target - sales),
              style: context.text.label),
        ],
    );
  }

  String _toGo(double left) {
    final today = now ?? DateTime.now();
    final days = DateTime(today.year, today.month + 1, 0).day - today.day + 1;
    final amount = AppFormatters.formatCurrency(left);
    return days == 1
        ? tr('{amount} to go today, the last day of the month', {'amount': amount})
        : tr('{amount} to go: {left} a day '
            'for {days} days, with today', {'amount': amount, 'left': AppFormatters.formatCurrency((left / days).ceilToDouble()), 'days': days});
  }
}

class _SalesTargetDialog extends StatefulWidget {
  const _SalesTargetDialog();

  @override
  State<_SalesTargetDialog> createState() => _SalesTargetDialogState();
}

class _SalesTargetDialogState extends State<_SalesTargetDialog> {
  late final _settings = context.read<SettingsProvider>();
  late final _amount =
      TextEditingController(text: _settings.monthlyTarget?.toStringAsFixed(0) ?? '');

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Monthly Sales Target')),
        content: TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(9),
          ],
          decoration: InputDecoration(
            labelText: tr('Net sales for a month'),
            prefixText: '₹ ',
            helperText: tr('Used for every month until you change it. Leave it empty for no target.'),
            helperMaxLines: 3,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          DialogSaveButton(
            label: tr('Save'),
            onSave: () async {
              await _settings.updateSetting('monthly_sales_target', _amount.text);
              return true;
            },
          ),
        ],
      );
}
