import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/prepaid.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/bill_dialogs.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/prepaid_history.dart';

/// What a customer has paid and not used yet, and everything that changed it.
class CreditScreen extends StatefulWidget {
  final int customerId;
  const CreditScreen({super.key, required this.customerId});

  @override
  State<CreditScreen> createState() => _CreditScreenState();
}

class _CreditScreenState extends State<CreditScreen> with LoadsData {
  final _dao = PrepaidDao();
  Customer? _customer;
  Prepaid? _credit;
  List<PrepaidLine> _history = const [];

  double get _balance => _credit?.balance ?? 0;

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async {
    _customer = await context.read<CustomerProvider>().getCustomer(widget.customerId);
    _credit = await _dao.getCredit(widget.customerId);
    _history = _credit == null ? const [] : await _dao.getHistory(_credit!.id!);
  }

  Future<void> _change(Future<void> Function() save, String done) =>
      saveAndReload(save, done, _load);

  Future<void> _add() async {
    final money = await askMoney(
      context,
      title: tr('Add Credit'),
      message: tr('Money {customer} pays now, for later bills. '
          'It counts as collected today.', {'customer': _customer?.name ?? tr('the customer')}),
      confirm: tr('Add'),
      askMethod: true,
      noteLabel: tr('Note (Optional)'),
      upiNote: 'Credit',
    );
    if (money == null || !mounted) return;
    await _change(
      () => _dao.addCredit(widget.customerId, money.amount, money.method,
          note: money.note.isEmpty ? null : money.note),
      tr('{amount} added as credit', {'amount': AppFormatters.formatCurrency(money.amount)}),
    );
  }

  Future<void> _refund() async {
    final money = await askMoney(
      context,
      title: tr('Give Credit Back'),
      message: tr('It is taken off today\'s collected money.'),
      confirm: tr('Give Back'),
      initial: _balance,
      max: _balance,
      askMethod: true,
      noteLabel: tr('Reason *'),
    );
    if (money == null || !mounted) return;
    await _change(() => _dao.refund(_credit!.id!, money.amount, money.method, money.note),
        tr('{amount} given back', {'amount': AppFormatters.formatCurrency(money.amount)}));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Credit'))),
        bottomNavigationBar: !isReady
            ? null
            : BottomActionBar(
                button: ElevatedButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(tr('Add Credit')),
                ),
              ),
        body: whenLoaded(() => ListView(
              padding: const EdgeInsets.all(AppSpace.l),
              children: [
                AppCard(children: [
                  Text(tr('{customer} has',
                      {'customer': _customer?.name ?? tr('Customer')}), style: context.text.body),
                  MainAmount(AppFormatters.formatCurrency(_balance)),
                  Text(tr('It can pay any bill and never expires.'), style: context.text.label),
                  if (_balance >= 1) ...[
                    const SizedBox(height: AppSpace.m),
                    OutlinedButton(onPressed: _refund, child: Text(tr('Give Back'))),
                  ],
                ]),
                const SizedBox(height: AppSpace.xl),
                if (_history.isEmpty)
                  EmptyState(
                    title: tr('No Credit Yet'),
                    subtitle: tr('Add money paid in advance, or keep the extra when a customer '
                        'pays more than the bill.'),
                    icon: Icons.savings_rounded,
                  )
                else ...[
                  SectionHeader(title: tr('History')),
                  const SizedBox(height: AppSpace.s),
                  PrepaidHistory(
                    _history,
                    onCancel: (id, reason) =>
                        _change(() => _dao.cancelEntry(id, reason), tr('Entry cancelled')),
                    onOpenBill: (id) async {
                      await context.push('/visit/$id');
                      if (mounted) await loadData(_load);
                    },
                  ),
                ],
              ],
            )),
      );
}
