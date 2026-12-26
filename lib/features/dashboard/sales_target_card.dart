import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';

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
        label: const Text('Set a Monthly Sales Target'),
      );
    }
    final reached = sales >= target;
    final color = reached ? AppColors.success : AppColors.primary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flag_rounded, color: color),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Sales Target',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              ),
              // Rounded down, so 100% is shown only once it is reached.
              Text('${(sales / target * 100).floor()}%',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
              IconButton(
                icon: const Icon(Icons.edit_rounded, size: 20),
                tooltip: 'Change sales target',
                onPressed: edit,
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (sales / target).clamp(0.0, 1.0),
              minHeight: 8,
              color: color,
              backgroundColor: AppColors.primaryContainer,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${AppFormatters.formatCurrency(sales)} of ${AppFormatters.formatCurrency(target)}',
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          ),
          Text(reached ? 'Target reached. Well done!' : _toGo(target - sales),
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  String _toGo(double left) {
    final today = now ?? DateTime.now();
    final days = DateTime(today.year, today.month + 1, 0).day - today.day + 1;
    final amount = AppFormatters.formatCurrency(left);
    return days == 1
        ? '$amount to go today, the last day of the month'
        : '$amount to go: ${AppFormatters.formatCurrency((left / days).ceilToDouble())} a day '
            'for $days days, with today';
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
        title: const Text('Monthly Sales Target'),
        content: TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(9),
          ],
          decoration: const InputDecoration(
            labelText: 'Net sales for a month',
            prefixText: '₹ ',
            helperText: 'Used for every month until you change it. Leave it empty for no target.',
            helperMaxLines: 3,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          DialogSaveButton(
            label: 'Save',
            onSave: () async {
              await _settings.updateSetting('monthly_sales_target', _amount.text);
              return true;
            },
          ),
        ],
      );
}
