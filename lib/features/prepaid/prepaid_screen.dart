import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/database.dart';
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
          ? '${package.customerName ?? 'Unknown'}, ${package.serviceName}'
          : '${package.serviceName} package',
      subtitle: [
        if (package.isEnded)
          '${AppFormatters.formatCurrency(package.balance)} was paid and not used'
        else
          expired ? 'Expired on $day' : 'Until $day',
        if (package.unpaid >= 1) '${AppFormatters.formatCurrency(package.unpaid)} still to pay',
      ].join('\n'),
      trailing: Text(
          package.isEnded ? 'Ended' : '${package.sessionsLeft} of ${package.sessions} left',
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
      title: 'Voucher ${voucher.codeLabel}',
      subtitle: [
        ?voucher.buyerName,
        expired ? 'Expired on $day' : 'Until $day',
      ].join('\n'),
      trailing: Text('${AppFormatters.formatCurrency(voucher.balance)} left', style: context.text.row),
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
        appBar: AppBar(title: const Text('Prepaid')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _show('/voucher/new'),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Sell Gift Voucher'),
        ),
        body: whenLoaded(() {
          final now = DateTime.now();
          final today = isoDate(now);
          final soon = isoDate(DateUtils.addDaysToDate(now, _soon));
          final expired = [for (final p in _open) if (p.isExpiredOn(today)) p];
          final left = [for (final p in _open) if (!p.isExpiredOn(today)) p];
          if (_open.isEmpty) {
            return const EmptyState(
              title: 'Nothing Prepaid Yet',
              subtitle: 'Sell a gift voucher here. To sell several sessions of a service, open '
                  'the customer and choose Sell Prepaid Package from the menu.',
              icon: Icons.confirmation_number_rounded,
            );
          }
          return ListView(padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.l, AppSpace.l, 96), children: [
            ..._section('Expire within $_soon days',
                [for (final p in left) if (p.expiryDate!.compareTo(soon) <= 0) p]),
            ..._section('Can be used',
                [for (final p in left) if (p.expiryDate!.compareTo(soon) > 0) p]),
            ..._section('Expired', expired),
          ]);
        }),
      );
}
