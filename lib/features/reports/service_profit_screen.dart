import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import 'report_widgets.dart';

/// What each service leaves after the products used for it.
class ServiceProfitScreen extends StatefulWidget {
  final String startDate;
  final String endDate;
  const ServiceProfitScreen({super.key, required this.startDate, required this.endDate});

  @override
  State<ServiceProfitScreen> createState() => _ServiceProfitScreenState();
}

class _ServiceProfitScreenState extends State<ServiceProfitScreen> with LoadsData {
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    loadData(() async =>
        _rows = await ReportDao().getServiceProfit(widget.startDate, widget.endDate));
  }

  static double _figure(Map<String, dynamic> row, String column) => (row[column] as num).toDouble();

  /// Costs are taken off in whole rupees, so that the figures shown add up.
  static double _left(Map<String, dynamic> row) =>
      _figure(row, 'revenue') - _figure(row, 'cost').roundToDouble();
  static String _signed(double amount) =>
      '${amount < 0 ? '- ' : ''}${AppFormatters.formatCurrency(amount.abs())}';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sales Less Product Cost')),
        body: whenLoaded(() {
          double sum(String column) => _rows.fold(0, (t, row) => t + _figure(row, column));
          const money = AppFormatters.formatCurrency;
          final unknown = sum('unknown').toInt();
          return ListView(
            padding: const EdgeInsets.all(AppSpace.l),
            children: [
              const Notice('This is not your profit. Rent, salaries, commission and other expenses '
                  'are not taken off.'),
              const SizedBox(height: AppSpace.m),
              ReportSummary(
                label: 'Left after product cost',
                value: _signed(sum('revenue') - sum('cost').roundToDouble()),
                figures: [
                  ('Service sales', money(sum('revenue'))),
                  ('Product cost', money(sum('cost'))),
                ],
              ),
              const SizedBox(height: AppSpace.xl),
              const SectionHeader(title: 'Services'),
              const SizedBox(height: AppSpace.s),
              BarList([
                for (final row in _rows)
                  (
                    name: '${row['name']}',
                    value: _signed(_left(row)),
                    amount: _left(row),
                    detail: _figure(row, 'cost') == 0
                        ? '${money(_figure(row, 'revenue'))} in sales, no product cost'
                        : '${money(_figure(row, 'revenue'))} in sales, '
                            '${money(_figure(row, 'cost'))} for products',
                    onTap: null,
                  ),
              ]),
              const SizedBox(height: AppSpace.s),
              Text(
                'Before discounts on the whole bill. Set what a service uses under Services, in its '
                'menu.${unknown > 0 ? ' $unknown older bill ${unknown == 1 ? 'line has' : 'lines have'} '
                    'no product cost.' : ''}',
                style: context.text.label,
              ),
            ],
          );
        }),
      );
}
