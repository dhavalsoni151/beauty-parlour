import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/gst.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';
import 'sales_target_card.dart';
import 'sales_trend_chart.dart';
import '../../shared/widgets/design.dart';

class FinancialTab extends StatelessWidget {
  final Map<String, dynamic> summary;

  /// The figures of the period before, and the dates it covers.
  final Map<String, dynamic> previous;
  final String previousDates;
  final List<Map<String, dynamic>> paymentBreakdown;

  /// The GST invoices of the period. Empty for a parlour without GST.
  final List<GstInvoice> invoices;

  /// Net sales for each day of the period.
  final List<Map<String, dynamic>> salesTrend;
  final DateRange range;

  /// Whether [summary] is about this month, which the sales target is for.
  final bool isThisMonth;

  /// Whether the parlour records expenses. Without them there is no profit.
  final bool showExpenses;

  const FinancialTab({
    super.key,
    required this.summary,
    required this.previous,
    required this.previousDates,
    required this.paymentBreakdown,
    this.invoices = const [],
    required this.salesTrend,
    required this.range,
    required this.isThisMonth,
    this.showExpenses = true,
  });

  /// More can be given back in a period than was received.
  static String _signed(double amount) =>
      '${amount < 0 ? '- ' : ''}${AppFormatters.formatCurrency(amount.abs())}';

  @override
  Widget build(BuildContext context) {
    final grossSales = (summary['gross_sales'] as num? ?? 0).toDouble();
    final products = (summary['product_sales'] as num? ?? 0).toDouble();
    final discounts = (summary['total_discounts'] as num? ?? 0).toDouble();
    final rewards = (summary['total_rewards'] as num? ?? 0).toDouble();
    final netSales = (summary['net_sales'] as num? ?? 0).toDouble();
    final collected = (summary['collected'] as num? ?? 0).toDouble();
    final pending = (summary['pending'] as num? ?? 0).toDouble();
    final writtenOff = (summary['written_off'] as num? ?? 0).toDouble();
    final expenses = (summary['total_expenses'] as num? ?? 0).toDouble();
    final profit = (summary['profit'] as num? ?? (collected - expenses)).toDouble();

    final prepaid = (summary['prepaid_received'] as num? ?? 0).toDouble();
    final prepaidUsed = (summary['prepaid_used'] as num? ?? 0).toDouble();
    final bills = (summary['visit_count'] as num? ?? 0).toInt();
    const money = AppFormatters.formatCurrency;
    const gap = SizedBox(height: AppSpace.l);

    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        ReportSummary(
          label: !showExpenses ? tr('Collected') : (profit < 0 ? tr('Loss') : tr('Profit')),
          value: money(showExpenses ? profit.abs() : collected),
          color: showExpenses && profit < 0 ? context.colors.error : null,
          sentence: showExpenses ? tr('{collected} collected, {expenses} spent',
              {'collected': money(collected), 'expenses': money(expenses)}) : null,
          figures: [
            (tr('Bills'), '$bills'),
            (tr('Average bill'), money(bills == 0 ? 0 : netSales / bills)),
            (tr('Still to pay'), money(pending)),
          ],
        ),
        if (isThisMonth) ...[gap, SalesTargetCard(sales: netSales)],
        if (salesTrend.isNotEmpty) ...[gap, SalesTrendChart(data: salesTrend, range: range)],
        gap,
        _Comparison(
          current: summary,
          previous: previous,
          previousDates: previousDates,
          showExpenses: showExpenses,
        ),
        if (paymentBreakdown.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xl),
          SectionHeader(title: tr('How Customers Paid')),
          const SizedBox(height: AppSpace.s),
          BarList([
            for (final d in paymentBreakdown)
              (
                name: PaymentMethodX.fromString(d['payment_method'] as String? ?? 'OTHER').label,
                value: money((d['total'] as num? ?? 0).toDouble()),
                amount: (d['total'] as num? ?? 0).toDouble(),
                detail: null,
                onTap: null,
              ),
          ]),
        ],
        const SizedBox(height: AppSpace.xl),
        SectionHeader(title: tr('Details')),
        const SizedBox(height: AppSpace.s),
        AppCard(children: [
          ValueRow(tr('Billed before discounts'), money(grossSales)),
          if (products > 0) ValueRow(tr('Of which products'), money(products)),
          ValueRow(tr('Discounts'), '- ${money(discounts)}'),
          if (rewards > 0) ValueRow(tr('Loyalty rewards used'), '- ${money(rewards)}'),
          ValueRow(tr('Net sales'), money(netSales)),
          const Divider(height: AppSpace.l),
          ValueRow(tr('Collected'), money(collected)),
          if (prepaid != 0) ValueRow(tr('Of which paid in advance'), _signed(prepaid)),
          if (prepaidUsed > 0) ValueRow(tr('Bills paid from earlier money'), money(prepaidUsed)),
          ValueRow(tr('Still to pay'), money(pending), color: pending > 0 ? context.colors.error : null),
          ValueRow(tr('Written off'), money(writtenOff)),
          if (showExpenses) ...[
            const Divider(height: AppSpace.l),
            ValueRow(tr('Expenses'), '- ${money(expenses)}'),
            ValueRow(tr('Profit'), '${profit < 0 ? '- ' : ''}${money(profit.abs())}', isTotal: true),
          ],
          const SizedBox(height: AppSpace.s),
          Text(
            [
            tr('Collected money counts on the day it was paid, so it can include older bills.'),
            if (prepaid != 0 || prepaidUsed > 0)
              tr('Money paid in advance counts when it is received, and is a sale when the service '
                  'is given.'),
            if (showExpenses) tr('Profit is collected money less expenses.'),
          ].join(' '),
            style: context.text.label,
          ),
        ]),
        if (invoices.any((i) => !i.isCancelled)) ...[
          const SizedBox(height: AppSpace.xl),
          const SectionHeader(title: 'GST'),
          const SizedBox(height: AppSpace.s),
          AppCard(children: [
            for (final r in gstByRate(invoices)) ...[
              Text(tr('At {rate}', {'rate': r.rate}), style: context.text.row),
              ValueRow(tr('Taxable value'), AppFormatters.formatCurrencyExact(r.taxable)),
              ValueRow(tr('CGST {half}',
                  {'half': r.half}), AppFormatters.formatCurrencyExact(r.cgst)),
              ValueRow(tr('SGST {half}',
                  {'half': r.half}), AppFormatters.formatCurrencyExact(r.cgst)),
              const Divider(height: AppSpace.l),
            ],
            Text(
              tr('Included in your sales, by visit date, paid or not. The Excel export lists every '
              'invoice for your accountant.'),
              style: context.text.label,
            ),
          ]),
        ],
      ],
    );
  }
}

/// Sales, collected money and expenses next to those of the period before.
class _Comparison extends StatelessWidget {
  final Map<String, dynamic> current;
  final Map<String, dynamic> previous;
  final String previousDates;
  final bool showExpenses;
  const _Comparison({
    required this.current,
    required this.previous,
    required this.previousDates,
    required this.showExpenses,
  });

  @override
  Widget build(BuildContext context) => AppCard(
        children: [
          Text(
            tr('Compared With Previous Period'),
            style: context.text.heading,
          ),
          const SizedBox(height: 4),
          Text(previousDates, style: context.text.label),
          const SizedBox(height: 8),
          for (final (label, key, moreIsGood) in [
            (tr('Net sales'), 'net_sales', true),
            (tr('Collected'), 'collected', true),
            if (showExpenses) (tr('Expenses'), 'total_expenses', false),
          ])
            _row(
              context, label,
              (current[key] as num? ?? 0).toDouble(),
              (previous[key] as num? ?? 0).toDouble(),
              moreIsGood,
            ),
        ],
  );

  Widget _row(BuildContext context, String label, double now, double before, bool moreIsGood) {
    final color = now == before
        ? context.colors.textSecondary
        : (now > before) == moreIsGood
        ? context.colors.success
        : context.colors.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: BesideOrBelow(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: context.text.body.copyWith(color: context.colors.textPrimary)),
            Text(
              tr('{now}, was {before}',
                  {'now': AppFormatters.formatCurrency(now), 'before': AppFormatters.formatCurrency(before)}),
              style: context.text.label,
            ),
          ],
        ),
        Text(changeLabel(now, before), style: context.text.row.copyWith(color: color)),
      ),
    );
  }
}

/// How [now] differs from [before], such as `+25%`. There is no percentage of
/// zero, so the amount is given instead.
String changeLabel(double now, double before) {
  if (now == before) return tr('No change');
  final sign = now > before ? '+' : '-';
  if (before <= 0) return '$sign${AppFormatters.formatCurrency((now - before).abs())}';
  final percent = (now - before).abs() / before * 100;
  return percent < 1 ? tr('{sign}under 1%', {'sign': sign}) : '$sign${percent.round()}%';
}
