import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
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

  Future<void> _change(Future<void> Function() save, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await trySave(context, save)) return;
    feelSaved();
    messenger.say(done);
    if (mounted) await loadData(_load);
  }

  Future<void> _add() async {
    final money = await askMoney(
      context,
      title: 'Add Credit',
      message: 'Money ${_customer?.name ?? 'the customer'} pays now, for later bills. '
          'It counts as collected today.',
      confirm: 'Add',
      askMethod: true,
      noteLabel: 'Note (Optional)',
      upiNote: 'Credit',
    );
    if (money == null || !mounted) return;
    await _change(
      () => _dao.addCredit(widget.customerId, money.amount, money.method,
          note: money.note.isEmpty ? null : money.note),
      '${AppFormatters.formatCurrency(money.amount)} added as credit',
    );
  }

  Future<void> _refund() async {
    final money = await askMoney(
      context,
      title: 'Give Credit Back',
      message: 'It is taken off today\'s collected money.',
      confirm: 'Give Back',
      initial: _balance,
      max: _balance,
      askMethod: true,
      noteLabel: 'Reason *',
    );
    if (money == null || !mounted) return;
    await _change(() => _dao.refund(_credit!.id!, money.amount, money.method, money.note),
        '${AppFormatters.formatCurrency(money.amount)} given back');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Credit')),
        bottomNavigationBar: !isReady
            ? null
            : BottomActionBar(
                button: ElevatedButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('Add Credit'),
                ),
              ),
        body: whenLoaded(() => ListView(
              padding: const EdgeInsets.all(AppSpace.l),
              children: [
                AppCard(children: [
                  Text('${_customer?.name ?? 'Customer'} has', style: context.text.body),
                  MainAmount(AppFormatters.formatCurrency(_balance)),
                  Text('It can pay any bill and never expires.', style: context.text.label),
                  if (_balance >= 1) ...[
                    const SizedBox(height: AppSpace.m),
                    OutlinedButton(onPressed: _refund, child: const Text('Give Back')),
                  ],
                ]),
                const SizedBox(height: AppSpace.xl),
                if (_history.isEmpty)
                  const EmptyState(
                    title: 'No Credit Yet',
                    subtitle: 'Add money paid in advance, or keep the extra when a customer '
                        'pays more than the bill.',
                    icon: Icons.savings_rounded,
                  )
                else ...[
                  const SectionHeader(title: 'History'),
                  const SizedBox(height: AppSpace.s),
                  PrepaidHistory(
                    _history,
                    onCancel: (id, reason) =>
                        _change(() => _dao.cancelEntry(id, reason), 'Entry cancelled'),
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
