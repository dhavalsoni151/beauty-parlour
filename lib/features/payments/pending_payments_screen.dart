import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Pending Payments'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note_rounded),
            tooltip: 'Edit reminder message',
            onPressed: () => showMessageTemplateDialog(context, MessageTemplate.paymentDue),
          ),
        ],
      ),
      body: Consumer<VisitProvider>(
        builder: (context, provider, _) {
          if (provider.loadFailed) return LoadError(onRetry: provider.retry);
          final visits = provider.pendingVisits;
          if (visits.isEmpty && provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          final totalPending = visits.fold(0.0, (s, v) => s + v.pendingAmount);

          if (visits.isEmpty) {
            return const EmptyState(
              title: 'No Pending Payments',
              subtitle: 'All payments are up to date!',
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
                      const Text('Still to pay', style: AppText.body),
                      Text(AppFormatters.formatCurrency(totalPending), style: AppText.amount),
                      Text(visits.length == 1 ? '1 bill' : '${visits.length} bills',
                          style: AppText.body),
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
                  Text(visit.customerName ?? 'Unknown', style: AppText.heading),
                  Text(
                    '${AppFormatters.formatDate(DateTime.parse(visit.visitDate))}, '
                    '${money(visit.totalPaid)} of ${money(visit.finalTotal)} paid',
                    style: AppText.label,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Text(money(visit.pendingAmount), style: AppText.title),
            PopupMenuButton<VoidCallback>(
              tooltip: 'More for this bill',
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: () => _showWriteOffDialog(context),
                  child: const Text('Write Off'),
                ),
              ],
            ),
          ],
        ),
        Text(
          lastReminded == null
              ? 'Not reminded yet'
              : 'Last reminded ${AppFormatters.formatDate(lastReminded!)}',
          style: AppText.label,
        ),
        const SizedBox(height: AppSpace.m),
        Padding(
          padding: const EdgeInsets.only(right: AppSpace.s),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _remind(context),
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: const Text('Remind'),
                ),
              ),
              const SizedBox(width: AppSpace.s),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _showPaymentDialog(context),
                  child: const Text('Receive'),
                ),
              ),
            ],
          ),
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
        title: 'Remind ${dues.customerName}',
        message: dues.message(settings.messageTemplate(MessageTemplate.paymentDue),
            parlourName: settings.parlourName),
      );
    }, failure: 'The message could not be shared. Please try again.');
    if (!shared || !context.mounted) return;
    await trySave(context, () => provider.recordPaymentReminder(dues),
        failure: 'The message was shared, but the date could not be recorded.');
  }

  Future<void> _showPaymentDialog(BuildContext context) async {
    if (await showReceivePaymentDialog(context, visit)) onRefresh();
  }

  Future<void> _showWriteOffDialog(BuildContext context) async {
    if (await showWriteOffDialog(context, visit)) onRefresh();
  }
}

