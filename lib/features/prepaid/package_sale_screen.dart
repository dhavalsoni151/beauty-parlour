import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/database.dart';
import '../../core/models/prepaid.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/bill_dialogs.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/prepaid_history.dart';
import 'prepaid_fields.dart';

/// A prepaid package a customer bought: what is left of it and what is still to
/// be paid.
class PackageSaleScreen extends StatefulWidget {
  final int id;
  const PackageSaleScreen({super.key, required this.id});

  @override
  State<PackageSaleScreen> createState() => _PackageSaleScreenState();
}

class _PackageSaleScreenState extends State<PackageSaleScreen> with LoadsData {
  final _dao = PrepaidDao();
  late Prepaid _package;
  List<PrepaidLine> _history = const [];

  String get _name => _package.customerName ?? 'the customer';

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async {
    _package = await _dao.get(widget.id);
    _history = await _dao.getHistory(widget.id);
  }

  Future<void> _change(Future<void> Function() save, String done) =>
      saveAndReload(save, done, _load);

  Future<void> _receive() async {
    final money = await askMoney(
      context,
      title: 'Receive Payment',
      message: 'For the ${_package.serviceName} package of $_name. It counts as collected today.',
      confirm: 'Receive',
      initial: _package.unpaid,
      max: _package.unpaid,
      askMethod: true,
      upiNote: 'Prepaid package',
    );
    if (money == null || !mounted) return;
    await _change(() => _dao.payPackage(widget.id, money.amount, money.method),
        '${AppFormatters.formatCurrency(money.amount)} received');
  }

  Future<void> _changeExpiry() async {
    final picked = await pickExpiry(context, DateTime.parse(_package.expiryDate!));
    if (picked == null || !mounted) return;
    await _change(() => _dao.setExpiry(widget.id, isoDate(picked)),
        'Can be used until ${AppFormatters.formatDate(picked)}');
  }

  Future<void> _end() async {
    final left = _package.balance;
    if (left < 1) {
      final reason = await askReason(
        context,
        title: 'End This Package?',
        message: 'No more sessions can be used. Nothing is left to give back.',
        confirm: 'End Package',
      );
      if (reason == null || !mounted) return;
      return _change(
          () => _dao.endPackage(widget.id, 0, PaymentMethod.cash, reason), 'Package ended');
    }
    final money = await askMoney(
      context,
      title: 'End This Package?',
      message: 'No more sessions can be used. ${AppFormatters.formatCurrency(left)} was paid and '
          'not used. How much is given back? The parlour keeps the rest.',
      confirm: 'End Package',
      initial: left,
      max: left,
      allowZero: true,
      askMethod: true,
      noteLabel: 'Reason *',
    );
    if (money == null || !mounted) return;
    await _change(
      () => _dao.endPackage(widget.id, money.amount, money.method, money.note),
      money.amount > 0
          ? 'Package ended, ${AppFormatters.formatCurrency(money.amount)} given back'
          : 'Package ended',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Prepaid Package'),
          actions: [
            if (isReady && (!_package.isEnded || _package.balance >= 1))
              PopupMenuButton<void>(
                tooltip: 'More for this package',
                itemBuilder: (_) => [
                  if (!_package.isEnded)
                    PopupMenuItem(onTap: _changeExpiry, child: const Text('Change Last Day')),
                  PopupMenuItem(onTap: _end, child: const Text('End Package')),
                ],
              ),
          ],
        ),
        bottomNavigationBar: !isReady || _package.unpaid < 1
            ? null
            : BottomActionBar(
                label: 'Still to pay',
                value: AppFormatters.formatCurrency(_package.unpaid),
                button: ElevatedButton(onPressed: _receive, child: const Text('Receive')),
              ),
        body: whenLoaded(() {
          final p = _package;
          final problem = p.sessionsLeft == 0 ? null : p.sessionProblem(isoDate(DateTime.now()));
          final day = AppFormatters.formatDate(DateTime.parse(p.expiryDate!));
          return ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
            AppCard(children: [
              Text('${p.serviceName} for $_name', style: context.text.body),
              MainAmount(p.sessionsLabel),
              Text('Sold on ${AppFormatters.formatDate(DateTime.parse(p.createdDate))}, '
                  'can be used until $day', style: context.text.label),
              const SizedBox(height: AppSpace.m),
              Figures([
                ('Price', AppFormatters.formatCurrency(p.price!)),
                ('Used', AppFormatters.formatCurrency(p.used)),
                ('Paid, not used', AppFormatters.formatCurrency(p.balance)),
              ]),
            ]),
            if (problem != null) ...[
              const SizedBox(height: AppSpace.m),
              Notice(problem, tone: NoticeTone.warning),
            ],
            const SizedBox(height: AppSpace.xl),
            const SectionHeader(title: 'History'),
            const SizedBox(height: AppSpace.s),
            if (_history.isEmpty)
              Text('Nothing was paid or used yet.', style: context.text.body)
            else
              PrepaidHistory(
                _history,
                onCancel: (id, reason) =>
                    _change(() => _dao.cancelEntry(id, reason), 'Entry cancelled'),
                onOpenBill: (id) async {
                  await context.push('/visit/$id');
                  if (mounted) await loadData(_load);
                },
              ),
          ]);
        }),
      );
}
