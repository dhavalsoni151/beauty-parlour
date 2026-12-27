import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/customer_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import 'design.dart';

/// Services to choose from, found by typing or by category. It starts with the
/// favourites if there are any. Each [Service] is shown by [rowBuilder],
/// usually as a [ServiceSelectRow].
class ServicePicker extends StatefulWidget {
  final List<Category> categories;
  final List<Service> services;
  final Widget Function(Service service) rowBuilder;

  /// Rows for everything chosen so far. Those the current category leaves out
  /// are listed first, under [chosenLabel], so nothing chosen is hidden.
  final List<({int? serviceId, Widget row})> chosen;
  final String chosenLabel;

  const ServicePicker({
    super.key,
    required this.categories,
    required this.services,
    required this.rowBuilder,
    required this.chosen,
    required this.chosenLabel,
  });

  @override
  State<ServicePicker> createState() => _ServicePickerState();
}

class _ServicePickerState extends State<ServicePicker> {
  static const _favourites = -1;
  static const _all = 0;

  final _query = TextEditingController();

  /// [_favourites], [_all] or the id of a category. Null until one is chosen.
  int? _chosenFilter;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = [
      for (final c in widget.categories)
        if (widget.services.any((s) => s.categoryId == c.id)) c,
    ];
    final services = [
      for (final c in categories) ..._inOrder(widget.services.where((s) => s.categoryId == c.id)),
    ];
    final favourites = services.where((s) => s.isFavorite).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    var filter = _chosenFilter ?? (favourites.isEmpty ? _all : _favourites);
    if (filter == _favourites && favourites.isEmpty) filter = _all;
    if (filter > 0 && !categories.any((c) => c.id == filter)) filter = _all;

    final query = _query.text.trim().toLowerCase();
    final sections = <(String?, List<Service>)>[
      if (query.isNotEmpty)
        (
          null,
          [
            for (final s in services)
              if ([
                s.name,
                s.serviceTypeName,
                s.categoryName,
              ].any((text) => (text ?? '').toLowerCase().contains(query)))
                s,
          ],
        )
      else if (filter == _favourites)
        (null, favourites)
      else
        for (final c in categories)
          if (filter == _all || filter == c.id)
            (filter == _all ? c.name : null, services.where((s) => s.categoryId == c.id).toList()),
    ];
    final shown = {
      for (final (_, list) in sections)
        for (final s in list) s.id,
    };
    final others = query.isNotEmpty
        ? const <Widget>[]
        : [
            for (final c in widget.chosen)
              if (!shown.contains(c.serviceId)) c.row,
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _query,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: tr('Search services'),
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: tr('Clear search'),
                    onPressed: () => setState(_query.clear),
                  ),
          ),
        ),
        if (query.isEmpty) ...[
          const SizedBox(height: AppSpace.s),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (value, label) in [
                  if (favourites.isNotEmpty) (_favourites, tr('Favourites')),
                  (_all, tr('All')),
                  for (final c in categories) (c.id!, c.name),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.s),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: value == filter,
                      onSelected: (_) => setState(() => _chosenFilter = value),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (others.isNotEmpty) _section(widget.chosenLabel, others),
        for (final (title, list) in sections)
          if (list.isNotEmpty) _section(title, [for (final s in list) widget.rowBuilder(s)]),
        if (query.isNotEmpty && shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.l),
            child: Text(
              tr('No service matches "{text}".', {'text': _query.text.trim()}),
              style: context.text.body,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  /// Services without a type first, then each type by name. Favourites come
  /// first within a type; otherwise the display order is kept.
  List<Service> _inOrder(Iterable<Service> services) {
    final types = <String, List<Service>>{};
    for (final s in services) {
      types.putIfAbsent(s.serviceTypeName ?? '', () => []).add(s);
    }
    return [
      for (final name in types.keys.toList()..sort()) ...[
        ...types[name]!.where((s) => s.isFavorite),
        ...types[name]!.where((s) => !s.isFavorite),
      ],
    ];
  }

  Widget _section(String? title, List<Widget> rows) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.m),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s),
            child: Text(title, style: context.text.heading),
          ),
        AppCard(divided: true, children: rows),
      ],
    ),
  );
}

/// A service that is added or removed by tapping it. Once selected its amount
/// can be typed, unless [fixedAmount] is set.
class ServiceSelectRow extends StatefulWidget {
  final Service service;

  /// The amount while selected, or null when it isn't.
  final double? amount;
  final bool fixedAmount;

  /// Shown under the name, after the service type.
  final String? note;
  final VoidCallback onToggle;
  final ValueChanged<double> onAmountChanged;

  const ServiceSelectRow({
    super.key,
    required this.service,
    required this.amount,
    this.fixedAmount = false,
    this.note,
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
    // Changed from outside, such as by sharing a package price. What the user
    // is typing already matches.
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
    final details = [
      if ((widget.service.serviceTypeName ?? '').isNotEmpty) widget.service.serviceTypeName!,
      ?widget.note,
    ].join(', ');
    return Material(
      color: isSelected ? context.brandTint : context.colors.surface,
      child: Semantics(
        checked: isSelected,
        child: InkWell(
          onTap: widget.onToggle,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.l, vertical: AppSpace.xs),
              child: Row(
                children: [
                  Icon(
                    isSelected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                    color: isSelected ? context.brandColor : context.colors.textSecondary,
                  ),
                  const SizedBox(width: AppSpace.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.service.name, style: context.text.row),
                        if (details.isNotEmpty) Text(details, style: context.text.label),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.s),
                  if (isSelected && !widget.fixedAmount)
                    SizedBox(
                      width: 96,
                      child: TextField(
                        controller: _amountCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        textAlign: TextAlign.right,
                        style: context.text.row,
                        decoration: const InputDecoration(
                          prefixText: '₹',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: AppSpace.m,
                            vertical: AppSpace.m,
                          ),
                          isDense: true, constraints: BoxConstraints(minHeight: 48),
                        ),
                        onChanged: (v) => widget.onAmountChanged(double.tryParse(v) ?? 0),
                      ),
                    )
                  else
                    Text(
                      AppFormatters.formatCurrency(amount ?? widget.service.defaultPrice),
                      style: context.text.row,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
