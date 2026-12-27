import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/models/prepaid.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/bill_dialogs.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/prepaid_history.dart';
import 'prepaid_fields.dart';

/// A gift voucher: its code to pass on, and what is left of it.
class VoucherScreen extends StatefulWidget {
  final int id;
  const VoucherScreen({super.key, required this.id});

  @override
  State<VoucherScreen> createState() => _VoucherScreenState();
}

class _VoucherScreenState extends State<VoucherScreen> with LoadsData {
  final _dao = PrepaidDao();
  late Prepaid _voucher;
  List<PrepaidLine> _history = const [];

  String get _left => AppFormatters.formatCurrency(_voucher.balance);
  String get _lastDay => AppFormatters.formatDate(DateTime.parse(_voucher.expiryDate!));

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async {
    _voucher = await _dao.get(widget.id);
    _history = await _dao.getHistory(widget.id);
  }

  Future<void> _change(Future<void> Function() save, String done) =>
      saveAndReload(save, done, _load);

  Future<void> _share() => WhatsAppShare.previewAndSend(
        context,
        title: 'Share Voucher',
        message: 'A gift voucher worth $_left for ${context.read<SettingsProvider>().brand.name}.\n\n'
            'Code: ${_voucher.codeLabel}\n'
            'It can be used until $_lastDay. Show the code when you pay.',
      );

  Future<void> _changeExpiry() async {
    final picked = await pickExpiry(context, DateTime.parse(_voucher.expiryDate!));
    if (picked == null || !mounted) return;
    await _change(() => _dao.setExpiry(widget.id, isoDate(picked)),
        'Can be used until ${AppFormatters.formatDate(picked)}');
  }

  Future<void> _giveBack() async {
    final money = await askMoney(
      context,
      title: 'Give This Voucher Back?',
      message: 'Its code stops working, and the money is taken off today\'s collected money.',
      confirm: 'Give Back',
      initial: _voucher.balance,
      min: _voucher.balance,
      max: _voucher.balance,
      askMethod: true,
      noteLabel: 'Reason *',
    );
    if (money == null || !mounted) return;
    await _change(
        () => _dao.giveBackVoucher(widget.id, money.method, money.note), '$_left given back');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Gift Voucher'),
          actions: [
            if (isReady && _voucher.balance >= 1)
              PopupMenuButton<void>(
                tooltip: 'More for this voucher',
                itemBuilder: (_) => [
                  PopupMenuItem(onTap: _changeExpiry, child: const Text('Change Last Day')),
                  if (_voucher.uses == 0)
                    PopupMenuItem(onTap: _giveBack, child: const Text('Give Back')),
                ],
              ),
          ],
        ),
        bottomNavigationBar: !isReady || _voucher.problemOn(isoDate(DateTime.now())) != null
            ? null
            : BottomActionBar(
                button: ElevatedButton.icon(
                  onPressed: _share,
                  icon: const Icon(Icons.share_rounded, size: 20),
                  label: const Text('Share Voucher'),
                ),
              ),
        body: whenLoaded(() {
          final v = _voucher;
          final problem = v.problemOn(isoDate(DateTime.now()));
          return ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
            AppCard(children: [
              Text(v.buyerName == null ? 'Code' : 'Code, bought by ${v.buyerName}',
                  style: context.text.body),
              MainAmount(v.codeLabel),
              Text('Sold on ${AppFormatters.formatDate(DateTime.parse(v.createdDate))}, '
                  'can be used until $_lastDay', style: context.text.label),
              const SizedBox(height: AppSpace.m),
              Figures([
                ('Value', AppFormatters.formatCurrency(v.price!)),
                ('Used', AppFormatters.formatCurrency(v.used)),
                ('Left', _left),
              ]),
            ]),
            if (problem != null) ...[
              const SizedBox(height: AppSpace.m),
              Notice(problem, tone: NoticeTone.warning),
            ],
            const SizedBox(height: AppSpace.xl),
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
          ]);
        }),
      );
}
