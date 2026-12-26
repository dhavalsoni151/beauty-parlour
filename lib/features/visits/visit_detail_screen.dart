import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/database/database.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/models/visit_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/utils/bill_share.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/bill_dialogs.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';

class VisitDetailScreen extends StatefulWidget {
  final int visitId;
  const VisitDetailScreen({super.key, required this.visitId});

  @override
  State<VisitDetailScreen> createState() => _VisitDetailScreenState();
}

class _VisitDetailScreenState extends State<VisitDetailScreen> with LoadsData {
  Visit? _visit;
  List<WriteOff> _writeOffs = [];

  bool get _isWrittenOff =>
      _writeOffs.any((w) => w.reversedDate == null) ||
      _visit?.paymentStatus == PaymentStatus.writtenOff;

  @override
  void initState() {
    super.initState();
    _loadVisit();
  }

  Future<void> _loadVisit() => loadData(_fetch);

  Future<void> _fetch() async {
    final provider = context.read<VisitProvider>();
    _visit = await provider.getVisit(widget.visitId);
    _writeOffs = await provider.getWriteOffs(widget.visitId);
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading || loadFailed) {
      return Scaffold(appBar: AppBar(), body: whenLoaded(() => const SizedBox()));
    }
    if (_visit == null) return const Scaffold(body: Center(child: Text('Visit not found')));
    final v = _visit!;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Bill #${v.id}'),
        actions: [
          if (!v.isCancelled) IconButton(
            onPressed: () => showShareBill(context, v.id!),
            icon: const Icon(Icons.share_rounded, size: 20),
            tooltip: 'Share bill',
          ),
          if (!v.isCancelled) IconButton(
            onPressed: () async {
              if (_isWrittenOff) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text(VisitDao.writtenOffMessage)));
                return;
              }
              final updated = await context.push<bool>('/new-visit?editVisitId=${v.id}');
              if (updated == true) _loadVisit();
            },
            icon: const Icon(Icons.edit_rounded, size: 20),
            tooltip: 'Edit visit',
          ),
          if (v.pendingAmount > 0)
            TextButton.icon(
              onPressed: () => _changeBill(showReceivePaymentDialog(context, v)),
              icon: const Icon(Icons.payments_rounded, size: 18),
              label: const Text('Receive'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Customer & date header
          _buildHeader(v),
          const SizedBox(height: 16),
          if (v.isCancelled) ...[
            _buildCancelledCard(v),
            const SizedBox(height: 12),
          ],
          // Package summary (financial impact of the package, if any)
          if (v.hasPackage) _buildPackageCard(v),
          if (v.hasPackage) const SizedBox(height: 12),
          // Services
          _buildServicesCard(v),
          const SizedBox(height: 12),
          // Payment summary
          _buildPaymentSummary(v),
          const SizedBox(height: 12),
          // Payment history
          if (v.payments.isNotEmpty) _buildPaymentHistory(v),
          const SizedBox(height: 12),
          if (_writeOffs.isNotEmpty) ...[
            _buildWriteOffs(),
            const SizedBox(height: 12),
          ],
          // Actions for pending
          if (v.paymentStatus == PaymentStatus.pending || v.paymentStatus == PaymentStatus.partiallyPaid)
            _buildPendingActions(v),
          if (_isWrittenOff && !v.isCancelled) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _confirmReverseWriteOff(v),
                icon: const Icon(Icons.undo_rounded),
                label: const Text('Reverse Write-Off'),
              ),
            ),
          ],
          if (!v.isCancelled) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => _changeBill(showCancelVisitDialog(context, v)),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Cancel This Bill'),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
            ),
          ],
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildHeader(Visit v) {
    return AppCard(children: [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(v.customerName ?? 'Unknown',
                  style: AppText.title),
                if (v.customerPhone != null && v.customerPhone!.isNotEmpty)
                  Text(v.customerPhone!, style: AppText.body),
                const SizedBox(height: 4),
                Text(AppFormatters.formatDateTime(DateTime.parse(v.visitDate)),
                  style: AppText.label),
              ],
            ),
          ),
          PaymentStatusBadge(status: v.paymentStatus),
        ],
      ),
    ]);
  }

  Widget _buildCancelledCard(Visit v) => _record(
        title: 'Cancelled',
        children: [
          if (v.cancelledDate != null)
            ValueRow('Date', AppFormatters.formatDateTime(DateTime.parse(v.cancelledDate!))),
          const SizedBox(height: 8),
          ValueRow('Reason', v.cancelReason ?? ''),
          const SizedBox(height: 8),
          const Text('This bill is not counted in any total.',
              style: AppText.label),
        ],
      );

  Widget _buildWriteOffs() => _record(
        title: 'Write-Off',
        children: [
          for (final w in _writeOffs) ...[
            ValueRow(
              w.reversedDate == null ? 'Amount' : 'Amount (reversed)',
              AppFormatters.formatCurrencyExact(w.amount),
              color: w.reversedDate == null
                  ? AppColors.textSecondary
                  : AppColors.textSecondary,
            ),
            const SizedBox(height: 8),
            ValueRow('Date', AppFormatters.formatDateTime(DateTime.parse(w.writeOffDate))),
            if (w.reversedDate != null) ...[
              const SizedBox(height: 8),
              ValueRow('Reversed', AppFormatters.formatDateTime(DateTime.parse(w.reversedDate!))),
            ],
            const SizedBox(height: 8),
            ValueRow('Reason', w.reason),
            if (w != _writeOffs.last) const Divider(height: 20),
          ],
        ],
      );

  Widget _buildServicesCard(Visit v) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Services', style: AppText.row),
          const SizedBox(height: 12),
          ...v.services.map((s) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                  child: Text(s.categoryNameSnapshot,
                    style: AppText.labelStrong.copyWith(color: AppColors.primary)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (s.serviceTypeNameSnapshot != null &&
                          s.serviceTypeNameSnapshot!.isNotEmpty)
                        Text(s.serviceTypeNameSnapshot!,
                            style: AppText.label),
                      Text(s.isPackageItem ? '${s.serviceNameSnapshot} (Package)' : s.serviceNameSnapshot,
                          style: AppText.body.copyWith(color: s.isPackageItem ? AppColors.warning : AppColors.textPrimary)),
                    ],
                  ),
                ),
                if (s.quantity > 1) Text('×${s.quantity} ', style: AppText.label),
                Text(AppFormatters.formatCurrency(s.total),
                  style: AppText.row.copyWith(color: AppColors.textSecondary)),
              ],
            ),
          )),
          const Divider(height: 12),
          Row(children: [
            const Expanded(child: Text('Subtotal', style: AppText.body)),
            Text(AppFormatters.formatCurrency(v.subtotal),
              style: AppText.row),
          ]),
          if (v.discountAmount > 0) ...[
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: Text('${v.couponCode == null ? 'Discount' : 'Coupon ${v.couponCode}'} (${v.discountType == DiscountType.percent ? "${v.discountValue.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}%" : "fixed"})',
                style: AppText.body.copyWith(color: AppColors.success))),
              Text('- ${AppFormatters.formatCurrency(v.discountAmount)}',
                style: AppText.row.copyWith(color: AppColors.success)),
            ]),
          ],
          const Divider(height: 12),
          Row(children: [
            const Expanded(child: Text('TOTAL', style: AppText.heading)),
            Text(AppFormatters.formatCurrency(v.finalTotal),
              style: AppText.heading.copyWith(color: AppColors.primary)),
          ]),
        ],
      ),
    );
  }

  Widget _buildPackageCard(Visit v) {
    final additionalTotal = v.subtotal - (v.packagePrice ?? 0);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warningLight.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.card_giftcard_rounded, size: 18, color: AppColors.warning),
              const SizedBox(width: 8),
              Expanded(child: Text(v.packageNameSnapshot ?? 'Package',
                style: AppText.heading)),
            ],
          ),
          const SizedBox(height: 12),
          ValueRow('Actual Service Amount', AppFormatters.formatCurrency(v.packageNormalTotal ?? 0)),
          const SizedBox(height: 8),
          ValueRow('Package Discount', '- ${AppFormatters.formatCurrency(v.packageDiscount ?? 0)}',
            color: AppColors.success),
          const SizedBox(height: 8),
          ValueRow('Package Amount', AppFormatters.formatCurrency(v.packagePrice ?? 0),
            color: AppColors.primary),
          if (additionalTotal > 0) ...[
            const SizedBox(height: 8),
            ValueRow('Additional Services', AppFormatters.formatCurrency(additionalTotal)),
          ],
        ],
      ),
    );
  }

  Widget _buildPaymentSummary(Visit v) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          ValueRow('Bill Total', AppFormatters.formatCurrency(v.finalTotal)),
          const SizedBox(height: 8),
          ValueRow('Paid', AppFormatters.formatCurrency(v.totalPaid),
            color: v.totalPaid > 0 ? AppColors.success : AppColors.textSecondary),
          const SizedBox(height: 8),
          ValueRow('Pending', AppFormatters.formatCurrency(v.pendingAmount),
            color: v.pendingAmount > 0 ? AppColors.error : AppColors.textSecondary),
        ],
      ),
    );
  }

  Widget _buildPaymentHistory(Visit v) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Payment History', style: AppText.row),
          const SizedBox(height: 12),
          ...v.payments.map((p) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Icon(Icons.payments_rounded, size: 16,
                    color: p.isCancelled ? AppColors.textSecondary : AppColors.success),
                const SizedBox(width: 8),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.paymentMethod.label,
                      style: AppText.row),
                    Text(AppFormatters.formatDateTime(DateTime.parse(p.paymentDate)),
                      style: AppText.label),
                    if (p.isCancelled)
                      Text('Cancelled: ${p.cancelReason ?? ''}',
                        style: AppText.label.copyWith(color: AppColors.error)),
                  ],
                )),
                Text(AppFormatters.formatCurrency(p.amount),
                  style: AppText.row.copyWith(color: p.isCancelled ? AppColors.textSecondary : AppColors.success, decoration: p.isCancelled ? TextDecoration.lineThrough : null)),
                if (!p.isCancelled && !v.isCancelled)
                  PopupMenuButton<Future<bool> Function(BuildContext, Payment)>(
                    tooltip: 'Change payment',
                    icon: const Icon(Icons.more_vert_rounded, size: 18, color: AppColors.textSecondary),
                    onSelected: (show) => _changeBill(show(context, p)),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: showCorrectPaymentDialog, child: Text('Correct payment')),
                      PopupMenuItem(value: showCancelPaymentDialog, child: Text('Cancel payment')),
                    ],
                  ),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildPendingActions(Visit v) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _changeBill(showReceivePaymentDialog(context, v)),
            icon: const Icon(Icons.payments_rounded),
            label: const Text('Receive Payment'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _changeBill(showWriteOffDialog(context, v)),
            icon: const Icon(Icons.money_off_rounded),
            label: const Text('Write Off'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              side: const BorderSide(color: AppColors.textSecondary),
            ),
          ),
        ),
      ],
    );
  }

  /// Reloads the bill once a dialog from bill_dialogs.dart may have changed it.
  Future<void> _changeBill(Future<bool> dialog) async {
    if (await dialog && mounted) await _loadVisit();
  }

  Future<void> _confirmReverseWriteOff(Visit v) async {
    final balance = (v.finalTotal - v.totalPaid).clamp(0.0, double.infinity);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reverse Write-Off?'),
        content: Text(balance > 0
            ? '${AppFormatters.formatCurrency(balance)} will be pending on this bill again.'
            : 'This bill is fully paid, so nothing will be pending.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reverse')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final dashboard = context.read<DashboardProvider>();
    String message;
    try {
      await context.read<VisitProvider>().reverseWriteOff(v.id!);
      await dashboard.loadDashboard();
      message = 'Write-off reversed';
    } on BillException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'The write-off could not be reversed. Please try again.';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
    if (mounted) await _loadVisit();
  }
}

Widget _record({required String title, required List<Widget> children}) => AppCard(children: [
      Text(title, style: AppText.heading),
      const SizedBox(height: 8),
      ...children,
    ]);
