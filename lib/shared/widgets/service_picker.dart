import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/customer_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';

/// Services to choose from: favourites first, then each category with its
/// service types. Every section can be collapsed. Each [Service] is shown by
/// [rowBuilder], usually as a [ServiceSelectRow].
class ServicePicker extends StatefulWidget {
  final List<Category> categories;
  final List<Service> services;
  final Widget Function(Service service) rowBuilder;
  final EdgeInsets sectionPadding;

  const ServicePicker({
    super.key,
    required this.categories,
    required this.services,
    required this.rowBuilder,
    required this.sectionPadding,
  });

  @override
  State<ServicePicker> createState() => _ServicePickerState();
}

class _ServicePickerState extends State<ServicePicker> {
  static const _favorites = '__favorites__';
  final _collapsed = <String>{};

  @override
  Widget build(BuildContext context) {
    final favorites = widget.services.where((s) => s.isFavorite).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (favorites.isNotEmpty)
          _section(
            sectionKey: _favorites,
            label: 'Favorites',
            icon: Icons.star_rounded,
            color: AppColors.warning,
            background: AppColors.warningLight,
            rows: () => favorites.map(widget.rowBuilder),
          ),
        for (final category in widget.categories)
          if (widget.services.any((s) => s.categoryId == category.id))
            _section(
              sectionKey: 'cat_${category.id}',
              label: category.name,
              icon: Icons.category_rounded,
              color: AppColors.secondary,
              background: AppColors.secondaryContainer,
              rows: () => _byType(widget.services.where((s) => s.categoryId == category.id)),
            ),
      ],
    );
  }

  /// Services without a type first, then each type by name. Favourites come
  /// first within a type; otherwise the display order is kept.
  Iterable<Widget> _byType(Iterable<Service> services) sync* {
    final types = <String?, List<Service>>{};
    for (final s in services) {
      types.putIfAbsent(s.serviceTypeName, () => []).add(s);
    }
    final names = types.keys.toList()
      ..sort((a, b) => a == null ? -1 : (b == null ? 1 : a.compareTo(b)));
    for (final name in names) {
      if (name != null) yield _typeHeader(name);
      yield* types[name]!.where((s) => s.isFavorite).map(widget.rowBuilder);
      yield* types[name]!.where((s) => !s.isFavorite).map(widget.rowBuilder);
    }
  }

  Widget _typeHeader(String name) => Padding(
    padding: const EdgeInsets.only(left: 4, top: 4, bottom: 4),
    child: Row(
      children: [
        const Icon(Icons.account_tree_rounded, size: 13, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          name,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    ),
  );

  Widget _section({
    required String sectionKey,
    required String label,
    required IconData icon,
    required Color color,
    required Color background,
    required Iterable<Widget> Function() rows,
  }) {
    final isCollapsed = _collapsed.contains(sectionKey);
    return Padding(
      padding: widget.sectionPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() {
              if (!_collapsed.add(sectionKey)) _collapsed.remove(sectionKey);
            }),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(8)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: color),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isCollapsed
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_up_rounded,
                    size: 18,
                    color: color,
                  ),
                ],
              ),
            ),
          ),
          if (!isCollapsed) ...[const SizedBox(height: 8), ...rows()],
        ],
      ),
    );
  }
}

/// A service that is added or removed by tapping it. Once selected its amount
/// can be typed, unless [fixedAmount] is set.
class ServiceSelectRow extends StatefulWidget {
  final Service service;

  /// The amount while selected, or null when it isn't.
  final double? amount;
  final bool fixedAmount;
  final double amountWidth;
  final VoidCallback onToggle;
  final ValueChanged<double> onAmountChanged;

  const ServiceSelectRow({
    super.key,
    required this.service,
    required this.amount,
    this.fixedAmount = false,
    this.amountWidth = 80,
    required this.onToggle,
    required this.onAmountChanged,
  });

  @override
  State<ServiceSelectRow> createState() => _ServiceSelectRowState();
}

class _ServiceSelectRowState extends State<ServiceSelectRow> {
  late final _amountCtrl = TextEditingController(text: _text);

  String get _text => (widget.amount ?? widget.service.defaultPrice).toStringAsFixed(0);

  @override
  void didUpdateWidget(covariant ServiceSelectRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Changed from outside, such as in the service's other row or by sharing a
    // package price. What the user is typing already matches.
    if (widget.amount == null || (double.tryParse(_amountCtrl.text) ?? 0) != widget.amount) {
      if (_amountCtrl.text != _text) _amountCtrl.text = _text;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final amount = widget.amount;
    final isSelected = amount != null;
    return GestureDetector(
      onTap: widget.onToggle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryContainer : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.divider,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? AppColors.primary : AppColors.textHint,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Icon(Icons.check_rounded, color: Colors.white, size: 14)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.service.name,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
                  color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
                ),
              ),
            ),
            if (isSelected && !widget.fixedAmount)
              SizedBox(
                width: widget.amountWidth,
                height: 32,
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.right,
                  decoration: const InputDecoration(
                    prefixText: '₹',
                    contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    isDense: true,
                  ),
                  onChanged: (v) => widget.onAmountChanged(double.tryParse(v) ?? 0),
                ),
              )
            else
              Text(
                AppFormatters.formatCurrency(amount ?? widget.service.defaultPrice),
                style: TextStyle(
                  fontSize: 13,
                  color: isSelected ? AppColors.accent : AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
