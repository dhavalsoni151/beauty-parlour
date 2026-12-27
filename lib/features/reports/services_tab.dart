import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import 'report_widgets.dart';
import 'service_profit_screen.dart';

Map<String, String> get _serviceSortOptions => {
  'revenue': tr('Highest Sales'),
  'quantity': tr('Most Popular'),
  'avg': tr('Highest Average'),
};

/// The report calls services without a type this.
String _name(Map<String, dynamic> row) =>
    row['name'] == '(No Type)' ? tr('(No Type)') : '${row['name']}';

/// The bar for a category, type or service, by the figure [sort] orders by.
BarItem _bar(Map<String, dynamic> row, String sort, {String? name, VoidCallback? onTap}) {
  const money = AppFormatters.formatCurrency;
  double figure(String column) => (row[column] as num? ?? 0).toDouble();
  final quantity = figure('quantity').toInt();
  final (amount, value) = switch (sort) {
    'quantity' => (figure('quantity'), tr('{quantity} times', {'quantity': quantity})),
    'avg' => (figure('avg_price'), money(figure('avg_price'))),
    _ => (figure('revenue'), money(figure('revenue'))),
  };
  return (
    name: name ?? _name(row),
    value: value,
    amount: amount,
    detail: [
      if (sort != 'quantity') quantity == 1 ? tr('Done once') : tr('Done {quantity} times',
          {'quantity': quantity}),
      if (sort != 'revenue') tr('{amount} in all', {'amount': money(figure('revenue'))}),
      if (sort != 'avg' && row['avg_price'] != null) tr('{amount} on average',
          {'amount': money(figure('avg_price'))}),
    ].join(', '),
    onTap: onTap,
  );
}

/// A service with its category and type, unless the screen already says them.
BarItem _serviceBar(Map<String, dynamic> row, String sort, {bool showPath = true}) => _bar(
      row,
      sort,
      name: showPath
          ? [
              _name(row),
              [row['category'], row['service_type']]
                  .whereType<String>()
                  .where((t) => t.isNotEmpty)
                  .join(', '),
            ].where((t) => t.isNotEmpty).join(' · ')
          : null,
    );

class ServicesTab extends StatelessWidget {
  final List<Map<String, dynamic>> topServices;
  final List<Map<String, dynamic>> topCategories;
  final String sort;
  final ValueChanged<String> onSortChanged;
  final String startDate;
  final String endDate;

  const ServicesTab({
    super.key,
    required this.topServices,
    required this.topCategories,
    required this.sort,
    required this.onSortChanged,
    required this.startDate,
    required this.endDate,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SortChips(value: sort, options: _serviceSortOptions, onChanged: onSortChanged),
        const SizedBox(height: 16),
        if (topCategories.isEmpty)
          EmptyState(
            title: tr('Nothing to Show'),
            subtitle: tr('No visits in this period. Choose another one above.'),
            icon: Icons.spa_rounded,
          )
        else ...[
          SectionHeader(title: tr('Categories')),
          Text(tr('Tap a category to see its services.'), style: context.text.label),
          const SizedBox(height: AppSpace.s),
          BarList([
            for (final c in topCategories)
              _bar(
                c,
                sort,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PageWidth(_ServiceTypeDrillScreen(
                      categoryName: '${c['name']}',
                      startDate: startDate,
                      endDate: endDate,
                    )),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: AppSpace.xl),
          SectionHeader(title: tr('Services')),
          const SizedBox(height: AppSpace.s),
          BarList([for (final row in topServices) _serviceBar(row, sort)]),
          if (context.shows(AppFeature.products)) ...[
            const SizedBox(height: AppSpace.xl),
            AppCard(divided: true, children: [
              AppRow(
                title: tr('Sales Less Product Cost'),
                subtitle: tr('What each service leaves after the products used'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PageWidth(
                        ServiceProfitScreen(startDate: startDate, endDate: endDate)),
                  ),
                ),
              ),
            ]),
          ],
        ],
      ],
    );
  }
}

/// Drill-down: service types within a category, then services within a type.
class _ServiceTypeDrillScreen extends StatefulWidget {
  final String categoryName;
  final String startDate;
  final String endDate;

  const _ServiceTypeDrillScreen({
    required this.categoryName,
    required this.startDate,
    required this.endDate,
  });

  @override
  State<_ServiceTypeDrillScreen> createState() => _ServiceTypeDrillScreenState();
}

class _ServiceTypeDrillScreenState extends State<_ServiceTypeDrillScreen> with LoadsData {
  final _reportDao = ReportDao();
  String _sort = 'revenue';
  List<Map<String, dynamic>> _types = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => loadData(_fetch);

  Future<void> _fetch() async {
    _types = await _reportDao.getTopServiceTypes(
      widget.startDate,
      widget.endDate,
      categoryName: widget.categoryName,
      sort: _sort,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(title: Text(widget.categoryName)),
      body: whenLoaded(
        () => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SortChips(
              value: _sort,
              options: _serviceSortOptions,
              onChanged: (s) {
                setState(() => _sort = s);
                _load();
              },
            ),
            const SizedBox(height: 16),
            if (_types.isEmpty)
              EmptyState(
                title: tr('Nothing to Show'),
                subtitle: tr('No services billed in this period. Choose another one above.'),
                icon: Icons.spa_rounded,
              )
            else
              BarList([
                for (final t in _types)
                  _bar(
                    t,
                    _sort,
                    onTap: () {
                      final isNoType = (t['is_no_type'] as num? ?? 0) == 1;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PageWidth(_ServiceListDrillScreen(
                            categoryName: widget.categoryName,
                            serviceTypeName: isNoType ? null : '${t['name']}',
                            serviceTypeIsNull: isNoType,
                            startDate: widget.startDate,
                            endDate: widget.endDate,
                          )),
                        ),
                      );
                    },
                  ),
              ]),
          ],
        ),
      ),
    );
  }
}

/// Deepest drill level: services within (category [+ service type]).
class _ServiceListDrillScreen extends StatefulWidget {
  final String categoryName;
  final String? serviceTypeName;
  final bool serviceTypeIsNull;
  final String startDate;
  final String endDate;

  const _ServiceListDrillScreen({
    required this.categoryName,
    required this.serviceTypeName,
    required this.serviceTypeIsNull,
    required this.startDate,
    required this.endDate,
  });

  @override
  State<_ServiceListDrillScreen> createState() => _ServiceListDrillScreenState();
}

class _ServiceListDrillScreenState extends State<_ServiceListDrillScreen> with LoadsData {
  final _reportDao = ReportDao();
  String _sort = 'revenue';
  List<Map<String, dynamic>> _services = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => loadData(_fetch);

  Future<void> _fetch() async {
    _services = await _reportDao.getTopServices(
      widget.startDate,
      widget.endDate,
      categoryName: widget.categoryName,
      serviceTypeName: widget.serviceTypeName,
      serviceTypeIsNull: widget.serviceTypeIsNull,
      sort: _sort,
      limit: 100,
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.serviceTypeIsNull
        ? tr('{categoryName} (No Type)', {'categoryName': widget.categoryName})
        : '${widget.categoryName} · ${widget.serviceTypeName}';
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(title: Text(title)),
      body: whenLoaded(
        () => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SortChips(
              value: _sort,
              options: _serviceSortOptions,
              onChanged: (s) {
                setState(() => _sort = s);
                _load();
              },
            ),
            const SizedBox(height: 16),
            if (_services.isEmpty)
              EmptyState(
                title: tr('Nothing to Show'),
                subtitle: tr('No services billed in this period. Choose another one above.'),
                icon: Icons.spa_rounded,
              )
            else
              BarList([for (final row in _services) _serviceBar(row, _sort, showPath: false)]),
          ],
        ),
      ),
    );
  }
}
