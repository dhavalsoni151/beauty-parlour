import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import 'report_widgets.dart';

const _serviceSortOptions = {
  'revenue': 'Highest Revenue',
  'quantity': 'Most Popular',
  'avg': 'Highest Avg',
};

/// The figure that [sort] orders by.
double _metric(Map<String, dynamic> row, String sort) {
  final column = switch (sort) {
    'quantity' => 'quantity',
    'avg' => 'avg_price',
    _ => 'revenue',
  };
  return (row[column] as num? ?? 0).toDouble();
}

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
        const SizedBox(height: 14),
        if (topCategories.isEmpty)
          const EmptyState(
            title: 'No Data',
            subtitle: 'No visits in this period',
            icon: Icons.spa_rounded,
          )
        else ...[
          const Text(
            'Top Categories (tap to drill down)',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          ...topCategories.asMap().entries.map((e) {
            final c = e.value;
            final color = AppColors.chartColors[e.key % AppColors.chartColors.length];
            return _DrillTile(
              data: c,
              color: color,
              amount: _metric(c, sort),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _ServiceTypeDrillScreen(
                    categoryName: '${c['name']}',
                    startDate: startDate,
                    endDate: endDate,
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
          const Text(
            'Top Services (overall)',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          ...topServices.asMap().entries.map((e) => _ServiceRow(rank: e.key, data: e.value)),
        ],
      ],
    );
  }
}

/// A category or service type that opens the next level of detail.
class _DrillTile extends StatelessWidget {
  final Map<String, dynamic> data;
  final Color color;
  final double amount;
  final VoidCallback onTap;

  const _DrillTile({
    required this.data,
    required this.color,
    required this.amount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ReportCard(
        radius: 12,
        child: ListTile(
          leading: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          title: Text(
            '${data['name']}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          subtitle: Text(
            '${data['visits']} visits • ${data['quantity']} qty',
            style: const TextStyle(fontSize: 11, color: AppColors.textHint),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppFormatters.formatCurrency(amount),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textHint),
            ],
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  final int rank;
  final Map<String, dynamic> data;

  const _ServiceRow({required this.rank, required this.data});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.chartColors[rank % AppColors.chartColors.length];
    final revenue = (data['revenue'] as num? ?? 0).toDouble();
    final qty = (data['quantity'] as num? ?? 0).toInt();
    final visits = (data['visits'] as num? ?? 0).toInt();
    final avg = (data['avg_price'] as num? ?? 0).toDouble();
    final path = [
      if ((data['category'] as String?)?.isNotEmpty ?? false) data['category'],
      if ((data['service_type'] as String?)?.isNotEmpty ?? false) data['service_type'],
      data['name'],
    ].join(' → ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Center(
                  child: Text(
                    '${rank + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  path,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                AppFormatters.formatCurrency(revenue),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 30),
            child: Text(
              '$visits visits • $qty qty • avg ${AppFormatters.formatCurrency(avg)}',
              style: const TextStyle(fontSize: 11, color: AppColors.textHint),
            ),
          ),
        ],
      ),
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
      backgroundColor: AppColors.background,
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
            const SizedBox(height: 14),
            const Text(
              'Service Types',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            if (_types.isEmpty)
              const EmptyState(
                title: 'No Data',
                subtitle: 'No services billed in this period',
                icon: Icons.spa_rounded,
              )
            else
              ..._types.asMap().entries.map((e) {
                final t = e.value;
                final isNoType = (t['is_no_type'] as num? ?? 0) == 1;
                final color = AppColors.chartColors[e.key % AppColors.chartColors.length];
                return _DrillTile(
                  data: t,
                  color: color,
                  amount: _metric(t, _sort),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _ServiceListDrillScreen(
                        categoryName: widget.categoryName,
                        serviceTypeName: isNoType ? null : '${t['name']}',
                        serviceTypeIsNull: isNoType,
                        startDate: widget.startDate,
                        endDate: widget.endDate,
                      ),
                    ),
                  ),
                );
              }),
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
        ? '${widget.categoryName} (No Type)'
        : '${widget.categoryName} → ${widget.serviceTypeName}';
    return Scaffold(
      backgroundColor: AppColors.background,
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
            const SizedBox(height: 14),
            if (_services.isEmpty)
              const EmptyState(
                title: 'No Data',
                subtitle: 'No services billed in this period',
                icon: Icons.spa_rounded,
              )
            else
              ..._services.asMap().entries.map((e) => _ServiceRow(rank: e.key, data: e.value)),
          ],
        ),
      ),
    );
  }
}
