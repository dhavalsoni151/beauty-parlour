import 'package:flutter/material.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/models/visit_models.dart';
import '../../core/models/appointment_models.dart';
import '../../core/utils/formatters.dart';
import 'design.dart';

class PaymentStatusBadge extends StatelessWidget {
  final PaymentStatus status;

  const PaymentStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) => switch (status) {
        PaymentStatus.paid =>
          StatusLabel(status.label, Icons.check_circle_rounded, context.colors.success),
        PaymentStatus.partiallyPaid =>
          StatusLabel(status.label, Icons.timelapse_rounded, context.colors.warning),
        PaymentStatus.pending => StatusLabel(status.label, Icons.schedule_rounded, context.colors.error),
        PaymentStatus.writtenOff =>
          StatusLabel(status.label, Icons.money_off_rounded, context.colors.textSecondary),
        PaymentStatus.cancelled =>
          StatusLabel(status.label, Icons.cancel_rounded, context.colors.textSecondary),
      };
}


class AppointmentStatusBadge extends StatelessWidget {
  final AppointmentStatus status;

  const AppointmentStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) => switch (status) {
        AppointmentStatus.pending =>
          StatusLabel(status.label, Icons.event_rounded, context.colors.textSecondary),
        AppointmentStatus.completed =>
          StatusLabel(status.label, Icons.check_circle_rounded, context.colors.success),
        AppointmentStatus.notAttended =>
          StatusLabel(status.label, Icons.event_busy_rounded, context.colors.error),
        AppointmentStatus.cancelled =>
          StatusLabel(status.label, Icons.cancel_rounded, context.colors.textSecondary),
      };
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const SectionHeader({super.key, required this.title, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    final name = Text(title, style: context.text.heading);
    if (action == null) return name;
    return BesideOrBelow(
      name,
      TextButton(
        onPressed: onAction,
        child: Text(action!, style: context.text.body.copyWith(color: context.brandColor)),
      ),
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
        prefixIcon: Icon(Icons.search_rounded, color: context.colors.textSecondary),
        suffixIcon: _hasText
            ? GestureDetector(
                onTap: () {
                  _controller.clear();
                  widget.onChanged('');
                  widget.onClear?.call();
                },
                child: Icon(Icons.clear_rounded, color: context.colors.textSecondary, size: 18),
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
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _EmptyPicture(icon),
            const SizedBox(height: AppSpace.l),
            Text(title, style: context.text.title, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(subtitle, style: context.text.body, textAlign: TextAlign.center),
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

/// A card with the icon of what is missing, on a circle in the parlour's pale
/// colour. Only decoration, so screen readers skip it.
class _EmptyPicture extends StatelessWidget {
  final IconData icon;
  const _EmptyPicture(this.icon);

  Widget _card(BuildContext context, {Widget? child}) => Container(
        width: 56,
        height: 64,
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.medium),
          border: Border.all(color: context.colors.divider),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(color: context.brandTint, shape: BoxShape.circle),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(angle: -0.2, child: _card(context)),
              _card(context, child: Icon(icon, color: context.brandColor, size: 32)),
            ],
          ),
        ),
      );
}

class ConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;

  /// "Cancel" when null.
  final String? cancelLabel;
  final Color? confirmColor;
  final VoidCallback onConfirm;

  const ConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.cancelLabel,
    this.confirmColor,
    required this.onConfirm,
  });

  static Future<bool> show(BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String? cancelLabel,
    Color? confirmColor,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => ConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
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
      content: Text(message, style: context.text.body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelLabel ?? tr('Cancel')),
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
    final color = isNegative ? context.colors.error : (showSign && amount > 0 ? context.colors.success : null);
    return Text(
      '$sign${AppFormatters.formatCurrency(amount)}',
      style: (style ?? context.text.row)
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
  final _selectedKey = GlobalKey();

  final _options = [
    'Today', 'Yesterday', 'This Week', 'This Month', 'Last Month', 'This Year', 'Custom'
  ];

  @override
  void initState() {
    super.initState();
    _selectedLabel = widget.initialLabel;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _selectRange(_selectedLabel);
      // The chosen period may be past the edge of a narrow screen.
      final chip = _selectedKey.currentContext;
      if (chip != null) Scrollable.ensureVisible(chip, alignment: 0.5);
    });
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
              key: selected ? _selectedKey : null,
              label: Text(tr(label)),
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
