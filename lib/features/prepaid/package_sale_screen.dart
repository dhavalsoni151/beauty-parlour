import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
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

  String get _name => _package.customerName ?? tr('the customer');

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
      title: tr('Receive Payment'),
      message: tr('For the {serviceName} package of {name}. It counts as collected today.',
          {'serviceName': _package.serviceName, 'name': _name}),
      confirm: tr('Receive'),
      initial: _package.unpaid,
      max: _package.unpaid,
      askMethod: true,
      upiNote: 'Prepaid package',
    );
    if (money == null || !mounted) return;
    await _change(() => _dao.payPackage(widget.id, money.amount, money.method),
        tr('{amount} received', {'amount': AppFormatters.formatCurrency(money.amount)}));
  }

  Future<void> _changeExpiry() async {
    final picked = await pickExpiry(context, DateTime.parse(_package.expiryDate!));
    if (picked == null || !mounted) return;
    await _change(() => _dao.setExpiry(widget.id, isoDate(picked)),
        tr('Can be used until {picked}', {'picked': AppFormatters.formatDate(picked)}));
  }

  Future<void> _end() async {
    final left = _package.balance;
    if (left < 1) {
      final reason = await askReason(
        context,
        title: tr('End This Package?'),
        message: tr('No more sessions can be used. Nothing is left to give back.'),
        confirm: tr('End Package'),
      );
      if (reason == null || !mounted) return;
      return _change(
          () => _dao.endPackage(widget.id, 0, PaymentMethod.cash, reason), tr('Package ended'));
    }
    final money = await askMoney(
      context,
      title: tr('End This Package?'),
      message: tr('No more sessions can be used. {left} was paid and '
          'not used. How much is given back? The parlour keeps the rest.', {'left': AppFormatters.formatCurrency(left)}),
      confirm: tr('End Package'),
      initial: left,
      max: left,
      allowZero: true,
      askMethod: true,
      noteLabel: tr('Reason *'),
    );
    if (money == null || !mounted) return;
    await _change(
      () => _dao.endPackage(widget.id, money.amount, money.method, money.note),
      money.amount > 0
          ? tr('Package ended, {amount} given back',
              {'amount': AppFormatters.formatCurrency(money.amount)})
          : tr('Package ended'),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(tr('Prepaid Package')),
          actions: [
            if (isReady && (!_package.isEnded || _package.balance >= 1))
              PopupMenuButton<void>(
                tooltip: tr('More for this package'),
                itemBuilder: (_) => [
                  if (!_package.isEnded)
                    PopupMenuItem(onTap: _changeExpiry, child: Text(tr('Change Last Day'))),
                  PopupMenuItem(onTap: _end, child: Text(tr('End Package'))),
                ],
              ),
          ],
        ),
        bottomNavigationBar: !isReady || _package.unpaid < 1
            ? null
            : BottomActionBar(
                label: tr('Still to pay'),
                value: AppFormatters.formatCurrency(_package.unpaid),
                button: ElevatedButton(onPressed: _receive, child: Text(tr('Receive'))),
              ),
        body: whenLoaded(() {
          final p = _package;
          final problem = p.sessionsLeft == 0 ? null : p.problemOn(isoDate(DateTime.now()));
          final day = AppFormatters.formatDate(DateTime.parse(p.expiryDate!));
          return ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
            AppCard(children: [
              Text(tr('{serviceName} for {name}',
                  {'serviceName': p.serviceName, 'name': _name}), style: context.text.body),
              MainAmount(p.sessionsLabel),
              Text(tr('Sold on {dateTime}, '
                  'can be used until {day}', {'dateTime': AppFormatters.formatDate(DateTime.parse(p.createdDate)), 'day': day}), style: context.text.label),
              const SizedBox(height: AppSpace.m),
              Figures([
                (tr('Price'), AppFormatters.formatCurrency(p.price!)),
                (tr('Used'), AppFormatters.formatCurrency(p.used)),
                (tr('Paid, not used'), AppFormatters.formatCurrency(p.balance)),
              ]),
            ]),
            if (problem != null) ...[
              const SizedBox(height: AppSpace.m),
              Notice(problem, tone: NoticeTone.warning),
            ],
            const SizedBox(height: AppSpace.xl),
            SectionHeader(title: tr('History')),
            const SizedBox(height: AppSpace.s),
            if (_history.isEmpty)
              Text(tr('Nothing was paid or used yet.'), style: context.text.body)
            else
              PrepaidHistory(
                _history,
                onCancel: (id, reason) =>
                    _change(() => _dao.cancelEntry(id, reason), tr('Entry cancelled')),
                onOpenBill: (id) async {
                  await context.push('/visit/$id');
                  if (mounted) await loadData(_load);
                },
              ),
          ]);
        }),
      );
}
