import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/models/message_template.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/models/visit_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/bill_dialogs.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/message_template_dialog.dart';
import '../../shared/widgets/design.dart';

class PendingPaymentsScreen extends StatefulWidget {
  const PendingPaymentsScreen({super.key});

  @override
  State<PendingPaymentsScreen> createState() => _PendingPaymentsScreenState();
}

class _PendingPaymentsScreenState extends State<PendingPaymentsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<VisitProvider>().loadPendingVisits();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        title: Text(tr('Pending Payments')),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note_rounded),
            tooltip: tr('Edit reminder message'),
            onPressed: () => showMessageTemplateDialog(context, MessageTemplate.paymentDue),
          ),
        ],
      ),
      body: Consumer<VisitProvider>(
        builder: (context, provider, _) {
          if (provider.loadFailed) return LoadError(onRetry: provider.retry);
          final visits = provider.pendingVisits;
          if (visits.isEmpty && provider.isLoading) {
            return const LoadingRows();
          }
          final totalPending = visits.fold(0.0, (s, v) => s + v.pendingAmount);

          if (visits.isEmpty) {
            return EmptyState(
              title: tr('No Pending Payments'),
              subtitle: tr('Every bill is paid.'),
              icon: Icons.check_circle_rounded,
            );
          }
          return RefreshIndicator(
            color: context.brandColor,
            onRefresh: provider.loadPendingVisits,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              itemCount: visits.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.m),
              itemBuilder: (context, i) => i == 0
                  ? AppCard(children: [
                      Text(tr('Still to pay'), style: context.text.body),
                      MainAmount(AppFormatters.formatCurrency(totalPending)),
                      Text(visits.length == 1 ? tr('1 bill') : tr('{visits} bills',
                          {'visits': visits.length}),
                          style: context.text.body),
                    ])
                  : _PendingCard(
                      visit: visits[i - 1],
                      lastReminded: provider.lastPaymentReminder(visits[i - 1].customerId),
                      onRefresh: provider.loadPendingVisits,
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _PendingCard extends StatelessWidget {
  final Visit visit;
  final DateTime? lastReminded;
  final VoidCallback onRefresh;

  const _PendingCard({required this.visit, required this.lastReminded, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    const money = AppFormatters.formatCurrency;
    return AppCard(
      onTap: () => context.push('/visit/${visit.id}').then((_) => onRefresh()),
      padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.s, AppSpace.l),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(visit.customerName ?? tr('Unknown'), style: context.text.heading),
                  Text(
                    tr('{dateTime}, '
                    '{totalPaid} of {finalTotal} paid', {'dateTime': AppFormatters.formatDate(DateTime.parse(visit.visitDate)), 'totalPaid': money(visit.totalPaid), 'finalTotal': money(visit.finalTotal)}),
                    style: context.text.label,
                  ),
                  if (context.hasLargeText) Text(money(visit.pendingAmount), style: context.text.title),
                ],
              ),
            ),
            if (!context.hasLargeText) ...[
              const SizedBox(width: AppSpace.s),
              Text(money(visit.pendingAmount), style: context.text.title),
            ],
            PopupMenuButton<VoidCallback>(
              tooltip: tr('More for this bill'),
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: () => _showWriteOffDialog(context),
                  child: Text(tr('Write Off')),
                ),
              ],
            ),
          ],
        ),
        Text(
          lastReminded == null
              ? tr('Not reminded yet')
              : tr('Last reminded {lastReminded}',
                  {'lastReminded': AppFormatters.formatDate(lastReminded!)}),
          style: context.text.label,
        ),
        const SizedBox(height: AppSpace.m),
        Padding(
          padding: const EdgeInsets.only(right: AppSpace.s),
          child: ButtonRow([
            OutlinedButton.icon(
              onPressed: () => _remind(context),
              icon: const Icon(Icons.chat_rounded, size: 18),
              label: Text(tr('Remind')),
            ),
            ElevatedButton(
              onPressed: () => _showPaymentDialog(context),
              child: Text(tr('Receive')),
            ),
          ]),
        ),
      ],
    );
  }

  /// One message covers all of the customer's unpaid bills.
  Future<void> _remind(BuildContext context) async {
    final provider = context.read<VisitProvider>();
    final settings = context.read<SettingsProvider>();
    final dues = provider.duesOf(visit.customerId);
    var shared = false;
    await trySave(context, () async {
      shared = await WhatsAppShare.previewAndSend(
        context,
        title: tr('Remind {customer}', {'customer': dues.customerName}),
        message: dues.message(settings.messageTemplate(MessageTemplate.paymentDue),
            parlourName: settings.parlourName),
        phone: visit.customerPhone,
      );
    }, failure: tr('The message could not be shared. Please try again.'));
    if (!shared || !context.mounted) return;
    await trySave(context, () => provider.recordPaymentReminder(dues),
        failure: tr('The message was shared, but the date could not be recorded.'));
  }

  Future<void> _showPaymentDialog(BuildContext context) async {
    if (await showReceivePaymentDialog(context, visit)) onRefresh();
  }

  Future<void> _showWriteOffDialog(BuildContext context) async {
    if (await showWriteOffDialog(context, visit)) onRefresh();
  }
}

