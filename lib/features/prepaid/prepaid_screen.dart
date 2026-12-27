import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/prepaid.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

/// A package in a list: what is left, until when, and what is still to pay.
class PrepaidPackageRow extends StatelessWidget {
  final Prepaid package;
  final bool showCustomer;
  final VoidCallback onTap;
  const PrepaidPackageRow(this.package, {super.key, this.showCustomer = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final day = AppFormatters.formatDate(DateTime.parse(package.expiryDate!));
    final expired = package.isExpiredOn(isoDate(DateTime.now()));
    return AppRow(
      title: showCustomer
          ? '${package.customerName ?? tr('Unknown')}, ${package.serviceName}'
          : tr('{serviceName} package', {'serviceName': package.serviceName}),
      subtitle: [
        if (package.isEnded)
          tr('{balance} was paid and not used',
              {'balance': AppFormatters.formatCurrency(package.balance)})
        else
          expired ? tr('Expired on {day}', {'day': day}) : tr('Until {day}', {'day': day}),
        if (package.unpaid >= 1) tr('{unpaid} still to pay',
            {'unpaid': AppFormatters.formatCurrency(package.unpaid)}),
      ].join('\n'),
      trailing: Text(
          package.isEnded ? tr('Ended') : tr('{sessionsLeft} of {sessions} left',
              {'sessionsLeft': package.sessionsLeft, 'sessions': package.sessions}),
          style: context.text.row),
      onTap: onTap,
    );
  }
}

class _VoucherRow extends StatelessWidget {
  final Prepaid voucher;
  final VoidCallback onTap;
  const _VoucherRow(this.voucher, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final day = AppFormatters.formatDate(DateTime.parse(voucher.expiryDate!));
    final expired = voucher.isExpiredOn(isoDate(DateTime.now()));
    return AppRow(
      title: tr('Voucher {codeLabel}', {'codeLabel': voucher.codeLabel}),
      subtitle: [
        ?voucher.buyerName,
        expired ? tr('Expired on {day}', {'day': day}) : tr('Until {day}', {'day': day}),
      ].join('\n'),
      trailing: Text(tr('{balance} left',
          {'balance': AppFormatters.formatCurrency(voucher.balance)}), style: context.text.row),
      onTap: onTap,
    );
  }
}

/// Everything sold in advance that can still be used, the first to expire first.
class PrepaidScreen extends StatefulWidget {
  const PrepaidScreen({super.key});

  @override
  State<PrepaidScreen> createState() => _PrepaidScreenState();
}

class _PrepaidScreenState extends State<PrepaidScreen> with LoadsData {
  /// Those that expire within this many days are listed first.
  static const _soon = 30;

  List<Prepaid> _open = const [];

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async {
    final dao = PrepaidDao();
    _open = [...await dao.getOpenPackages(), ...await dao.getOpenVouchers()]
      ..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));
  }

  Future<void> _show(String location) async {
    await context.push(location);
    if (mounted) await loadData(_load);
  }

  List<Widget> _section(String title, List<Prepaid> found) => [
        if (found.isNotEmpty) ...[
          SectionHeader(title: title),
          const SizedBox(height: AppSpace.s),
          AppCard(divided: true, children: [
            for (final p in found)
              if (p.kind == PrepaidKind.voucher)
                _VoucherRow(p, onTap: () => _show('/voucher/${p.id}'))
              else
                PrepaidPackageRow(p,
                    showCustomer: true, onTap: () => _show('/prepaid-package/${p.id}')),
          ]),
          const SizedBox(height: AppSpace.xl),
        ],
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Prepaid'))),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _show('/voucher/new'),
          icon: const Icon(Icons.add_rounded),
          label: Text(tr('Sell Gift Voucher')),
        ),
        body: whenLoaded(() {
          final now = DateTime.now();
          final today = isoDate(now);
          final soon = isoDate(DateUtils.addDaysToDate(now, _soon));
          final expired = [for (final p in _open) if (p.isExpiredOn(today)) p];
          final left = [for (final p in _open) if (!p.isExpiredOn(today)) p];
          if (_open.isEmpty) {
            return EmptyState(
              title: tr('Nothing Prepaid Yet'),
              subtitle: tr('Sell a gift voucher here. To sell several sessions of a service, open '
                  'the customer and choose Sell Prepaid Package from the menu.'),
              icon: Icons.confirmation_number_rounded,
            );
          }
          return ListView(padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.l, AppSpace.l, 96), children: [
            ..._section(tr('Expire within {soon} days', {'soon': _soon}),
                [for (final p in left) if (p.expiryDate!.compareTo(soon) <= 0) p]),
            ..._section(tr('Can be used'),
                [for (final p in left) if (p.expiryDate!.compareTo(soon) > 0) p]),
            ..._section(tr('Expired'), expired),
          ]);
        }),
      );
}
