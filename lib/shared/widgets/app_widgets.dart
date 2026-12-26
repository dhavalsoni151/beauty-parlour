import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/models/visit_models.dart';
import '../../core/models/appointment_models.dart';
import '../../core/utils/formatters.dart';
import 'design.dart';

class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? subtitle;
  final VoidCallback? onTap;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => AppCard(onTap: onTap, children: [
        Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: AppSpace.s),
            Expanded(child: Text(title, style: AppText.label)),
            if (onTap != null)
              const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textSecondary),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        Text(value, style: AppText.title),
        if (subtitle != null) Text(subtitle!, style: AppText.label),
      ]);
}

class PaymentStatusBadge extends StatelessWidget {
  final PaymentStatus status;

  const PaymentStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) => switch (status) {
        PaymentStatus.paid =>
          StatusLabel(status.label, Icons.check_circle_rounded, AppColors.success),
        PaymentStatus.partiallyPaid =>
          StatusLabel(status.label, Icons.timelapse_rounded, AppColors.warning),
        PaymentStatus.pending => StatusLabel(status.label, Icons.schedule_rounded, AppColors.error),
        PaymentStatus.writtenOff =>
          StatusLabel(status.label, Icons.money_off_rounded, AppColors.textSecondary),
        PaymentStatus.cancelled =>
          StatusLabel(status.label, Icons.cancel_outlined, AppColors.textSecondary),
      };
}


class AppointmentStatusBadge extends StatelessWidget {
  final AppointmentStatus status;

  const AppointmentStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) => switch (status) {
        AppointmentStatus.pending =>
          StatusLabel(status.label, Icons.event_rounded, AppColors.textSecondary),
        AppointmentStatus.completed =>
          StatusLabel(status.label, Icons.check_circle_rounded, AppColors.success),
        AppointmentStatus.notAttended =>
          StatusLabel(status.label, Icons.event_busy_rounded, AppColors.error),
        AppointmentStatus.cancelled =>
          StatusLabel(status.label, Icons.cancel_outlined, AppColors.textSecondary),
      };
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const SectionHeader({super.key, required this.title, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title,
          style: AppText.heading),
        const Spacer(),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(action!, style: AppText.body.copyWith(color: context.brandColor)),
          ),
      ],
    );
  }
}

class AppSearchBar extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;

  const AppSearchBar({super.key, required this.hint, required this.onChanged, this.onClear});

  @override
  State<AppSearchBar> createState() => _AppSearchBarState();
}

class _AppSearchBarState extends State<AppSearchBar> {
  final _controller = TextEditingController();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() => _hasText = _controller.text.isNotEmpty));
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textSecondary),
        suffixIcon: _hasText
            ? GestureDetector(
                onTap: () {
                  _controller.clear();
                  widget.onChanged('');
                  widget.onClear?.call();
                },
                child: const Icon(Icons.clear_rounded, color: AppColors.textSecondary, size: 18),
              )
            : null,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class EmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.textSecondary, size: 48),
            const SizedBox(height: 24),
            Text(title, style: AppText.title, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(subtitle, style: AppText.body, textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 24),
              ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class ConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final Color? confirmColor;
  final VoidCallback onConfirm;

  const ConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.confirmColor,
    required this.onConfirm,
  });

  static Future<bool> show(BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    Color? confirmColor,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => ConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        confirmColor: confirmColor,
        onConfirm: () => Navigator.pop(ctx, true),
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: Text(message, style: AppText.body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: onConfirm,
          style: ElevatedButton.styleFrom(
            backgroundColor: confirmColor ?? context.brandColor,
          ),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

class AmountText extends StatelessWidget {
  final double amount;
  final TextStyle? style;
  final bool showSign;
  final bool isNegative;

  const AmountText(this.amount, {super.key, this.style, this.showSign = false, this.isNegative = false});

  @override
  Widget build(BuildContext context) {
    final sign = showSign && amount > 0 ? '+' : '';
    final color = isNegative ? AppColors.error : (showSign && amount > 0 ? AppColors.success : null);
    return Text(
      '$sign${AppFormatters.formatCurrency(amount)}',
      style: (style ?? AppText.row)
          .copyWith(color: style?.color ?? color),
    );
  }
}

class DateRangeSelector extends StatefulWidget {
  final Function(String startDate, String endDate, String label) onRangeSelected;
  final String initialLabel;

  const DateRangeSelector({
    super.key,
    required this.onRangeSelected,
    this.initialLabel = 'This Month',
  });

  @override
  State<DateRangeSelector> createState() => _DateRangeSelectorState();
}

class _DateRangeSelectorState extends State<DateRangeSelector> {
  late String _selectedLabel;

  final _options = [
    'Today', 'Yesterday', 'This Week', 'This Month', 'Last Month', 'This Year', 'Custom'
  ];

  @override
  void initState() {
    super.initState();
    _selectedLabel = widget.initialLabel;
    WidgetsBinding.instance.addPostFrameCallback((_) => _selectRange(_selectedLabel));
  }

  void _selectRange(String label) {
    DateRange range;
    switch (label) {
      case 'Today': range = DateRange.today(); break;
      case 'Yesterday': range = DateRange.yesterday(); break;
      case 'This Week': range = DateRange.thisWeek(); break;
      case 'Last Month': range = DateRange.lastMonth(); break;
      case 'This Year': range = DateRange.thisYear(); break;
      default: range = DateRange.thisMonth();
    }
    widget.onRangeSelected(
      range.start.toIso8601String(),
      range.endExclusive.toIso8601String(),
      label,
    );
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: context.brandColor),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      final range = DateRange.custom(picked.start, picked.end);
      widget.onRangeSelected(
        range.start.toIso8601String(),
        range.endExclusive.toIso8601String(),
        'Custom',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: _options.map((label) {
          final selected = _selectedLabel == label;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(label),
              selected: selected,
              onSelected: (_) {
                setState(() => _selectedLabel = label);
                if (label == 'Custom') {
                  _pickCustomRange();
                } else {
                  _selectRange(label);
                }
              },
            ),
          );
        }).toList(),
      ),
    );
  }
}
