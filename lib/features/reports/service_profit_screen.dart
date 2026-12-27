import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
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
        appBar: AppBar(title: Text(tr('Sales Less Product Cost'))),
        body: whenLoaded(() {
          double sum(String column) => _rows.fold(0, (t, row) => t + _figure(row, column));
          const money = AppFormatters.formatCurrency;
          final unknown = sum('unknown').toInt();
          return ListView(
            padding: const EdgeInsets.all(AppSpace.l),
            children: [
              Notice(tr('This is not your profit. Rent, salaries, commission and other expenses '
                  'are not taken off.')),
              const SizedBox(height: AppSpace.m),
              ReportSummary(
                label: tr('Left after product cost'),
                value: _signed(sum('revenue') - sum('cost').roundToDouble()),
                figures: [
                  (tr('Service sales'), money(sum('revenue'))),
                  (tr('Product cost'), money(sum('cost'))),
                ],
              ),
              const SizedBox(height: AppSpace.xl),
              SectionHeader(title: tr('Services')),
              const SizedBox(height: AppSpace.s),
              BarList([
                for (final row in _rows)
                  (
                    name: '${row['name']}',
                    value: _signed(_left(row)),
                    amount: _left(row),
                    detail: _figure(row, 'cost') == 0
                        ? tr('{revenue} in sales, no product cost',
                            {'revenue': money(_figure(row, 'revenue'))})
                        : tr('{revenue} in sales, '
                            '{cost} for products', {'revenue': money(_figure(row, 'revenue')), 'cost': money(_figure(row, 'cost'))}),
                    onTap: null,
                  ),
              ]),
              const SizedBox(height: AppSpace.s),
              Text(
                [
                tr('Before discounts on the whole bill. Set what a service uses under Services, in '
                    'its menu.'),
                if (unknown == 1)
                  tr('1 older bill line has no product cost.')
                else if (unknown > 1)
                  tr('{unknown} older bill lines have no product cost.', {'unknown': unknown}),
              ].join(' '),
                style: context.text.label,
              ),
            ],
          );
        }),
      );
}
