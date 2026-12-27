import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';

double _number(Map<String, dynamic> stats, String key) => (stats[key] as num? ?? 0).toDouble();

String _money(Map<String, dynamic> stats, String key) =>
    AppFormatters.formatCurrency(_number(stats, key));

/// The things done most often, in one tap.
class QuickActions extends StatelessWidget {
  final void Function(String route) onOpen;
  const QuickActions({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final actions = [
      _action(context, tr('New Visit'), Icons.add_circle_rounded, context.brandColor, '/new-visit'),
      _action(context, tr('Customer'), Icons.person_add_rounded, colors.textSecondary,
          '/customer/new'),
      if (context.shows(AppFeature.expenses))
        _action(context, tr('Expense'), Icons.receipt_rounded, colors.warning, '/expenses'),
      _action(context, tr('Pending'), Icons.pending_actions_rounded, colors.error,
          '/pending-payments'),
    ];
    if (context.hasLargeText) return CardPairs(actions);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.s,
        children: [for (final action in actions) Expanded(child: action)],
      ),
    );
  }

  Widget _action(BuildContext context, String label, IconData icon, Color color, String route) =>
      Semantics(
        button: true,
        child: AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.m),
          onTap: () => onOpen(route),
          children: [
            Icon(icon, color: color),
            const SizedBox(height: AppSpace.xs),
            Text(label,
                style: context.text.labelStrong.copyWith(color: color),
                textAlign: TextAlign.center),
          ],
        ),
      );
}

/// One figure on a card of its own.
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
            Expanded(child: Text(title, style: context.text.label)),
            if (onTap != null)
              Icon(Icons.chevron_right_rounded, size: 18, color: context.colors.textSecondary),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: context.text.title),
          ),
        ),
        if (subtitle != null) Text(subtitle!, style: context.text.label),
      ]);
}

/// Cards two in a row, of equal height. An odd one at the end takes the whole
/// width, and so does every card when the text is large.
class CardPairs extends StatelessWidget {
  final List<Widget> cards;
  const CardPairs(this.cards, {super.key});

  @override
  Widget build(BuildContext context) {
    final inRow = context.hasLargeText ? 1 : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.m,
      children: [
        for (var i = 0; i < cards.length; i += inRow)
          if (inRow == 1 || i + 1 == cards.length)
            cards[i]
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.m,
                children: [Expanded(child: cards[i]), Expanded(child: cards[i + 1])],
              ),
            ),
      ],
    );
  }
}

/// Expenses and profit, for a parlour that records its expenses.
List<Widget> _expensesAndProfit(BuildContext context, Map<String, dynamic> stats) {
  if (!context.shows(AppFeature.expenses)) return const [];
  final isLoss = _number(stats, 'profit') < 0;
  return [
    StatCard(
      title: tr('Expenses'),
      value: _money(stats, 'total_expenses'),
      icon: Icons.shopping_bag_rounded,
      color: context.colors.warning,
    ),
    StatCard(
      title: tr('Profit'),
      value: _money(stats, 'profit'),
      icon: isLoss ? Icons.trending_down_rounded : Icons.trending_up_rounded,
      color: isLoss ? context.colors.error : context.colors.success,
    ),
  ];
}

class TodayFigures extends StatelessWidget {
  final Map<String, dynamic> stats;

  /// Bills of any date that are not fully paid.
  final int pendingBills;
  final double pendingTotal;
  final VoidCallback onPending;

  const TodayFigures({
    super.key,
    required this.stats,
    required this.pendingBills,
    required this.pendingTotal,
    required this.onPending,
  });

  @override
  Widget build(BuildContext context) => CardPairs([
        StatCard(
          title: tr('Collected'),
          value: _money(stats, 'collected'),
          icon: Icons.payments_rounded,
          color: context.colors.success,
        ),
        ..._expensesAndProfit(context, stats),
        StatCard(
          title: tr('Visits'),
          value: '${stats['visit_count'] ?? 0}',
          icon: Icons.people_rounded,
          color: context.brandColor,
        ),
        StatCard(
          title: tr('Pending payments'),
          value: AppFormatters.formatCurrency(pendingTotal),
          icon: Icons.pending_actions_rounded,
          color: context.colors.error,
          subtitle: switch (pendingBills) {
            0 => tr('Every bill is paid'),
            1 => tr('1 bill'),
            _ => tr('{pendingBills} bills', {'pendingBills': pendingBills}),
          },
          onTap: onPending,
        ),
      ]);
}

class MonthFigures extends StatelessWidget {
  final Map<String, dynamic> stats;
  const MonthFigures({super.key, required this.stats});

  @override
  Widget build(BuildContext context) => CardPairs([
        StatCard(
          title: tr('Net sales'),
          value: _money(stats, 'net_sales'),
          icon: Icons.store_rounded,
          color: context.brandColor,
        ),
        StatCard(
          title: tr('Collected'),
          value: _money(stats, 'collected'),
          icon: Icons.account_balance_wallet_rounded,
          color: context.colors.success,
        ),
        ..._expensesAndProfit(context, stats),
        StatCard(
          title: tr('New customers'),
          value: '${stats['new_customers'] ?? 0}',
          icon: Icons.person_add_rounded,
          color: context.colors.textSecondary,
        ),
        StatCard(
          title: tr('Came back'),
          value: '${stats['returning_customers'] ?? 0}',
          icon: Icons.replay_rounded,
          color: context.colors.textSecondary,
        ),
      ]);
}

class PackageFigures extends StatelessWidget {
  final Map<String, dynamic> stats;
  const PackageFigures({super.key, required this.stats});

  @override
  Widget build(BuildContext context) => CardPairs([
        StatCard(
          title: tr('Packages sold'),
          value: '${stats['packages_sold'] ?? 0}',
          icon: Icons.card_giftcard_rounded,
          color: context.colors.warning,
        ),
        StatCard(
          title: tr('Package sales'),
          value: _money(stats, 'package_revenue'),
          icon: Icons.account_balance_wallet_rounded,
          color: context.brandColor,
        ),
        StatCard(
          title: tr('Package discount'),
          value: _money(stats, 'package_discount'),
          icon: Icons.percent_rounded,
          color: context.colors.success,
        ),
        StatCard(
          title: tr('Active packages'),
          value: '${stats['active_packages'] ?? 0}',
          icon: Icons.check_circle_rounded,
          color: context.colors.textSecondary,
        ),
        StatCard(
          title: tr('Ends soon'),
          value: '${stats['packages_expiring_soon'] ?? 0}',
          icon: Icons.schedule_rounded,
          color: context.colors.warning,
        ),
      ]);
}

/// The latest visits, newest first. A tap opens the bill.
class RecentVisits extends StatelessWidget {
  final List<Visit> visits;
  final void Function(String route) onOpen;
  const RecentVisits({super.key, required this.visits, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    if (visits.isEmpty) {
      return AppCard(children: [Text(tr('No visits yet'), style: context.text.body)]);
    }
    return AppCard(
      divided: true,
      children: [
        for (final v in visits)
          AppRow(
            title: v.customerName ?? tr('Customer #{customerId}', {'customerId': v.customerId}),
            subtitle: [
              AppFormatters.formatDate(DateTime.parse(v.visitDate)),
              if (v.services.isNotEmpty) v.services.map((s) => s.serviceNameSnapshot).join(', '),
            ].join('\n'),
            trailing: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(AppFormatters.formatCurrency(v.finalTotal), style: context.text.row),
                PaymentStatusBadge(status: v.paymentStatus),
              ],
            ),
            onTap: () => onOpen('/visit/${v.id}'),
          ),
      ],
    );
  }
}
