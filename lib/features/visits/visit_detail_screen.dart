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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(v.customerName ?? 'Unknown',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                if (v.customerPhone != null && v.customerPhone!.isNotEmpty)
                  Text(v.customerPhone!, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13)),
                const SizedBox(height: 4),
                Text(AppFormatters.formatDateTime(DateTime.parse(v.visitDate)),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
              ],
            ),
          ),
          PaymentStatusBadge(status: v.paymentStatus),
        ],
      ),
    );
  }

  Widget _buildCancelledCard(Visit v) => _RecordCard(
        title: 'Cancelled',
        children: [
          if (v.cancelledDate != null)
            _InfoRow('Date', AppFormatters.formatDateTime(DateTime.parse(v.cancelledDate!))),
          const SizedBox(height: 6),
          _InfoRow('Reason', v.cancelReason ?? ''),
          const SizedBox(height: 6),
          const Text('This bill is not counted in any total.',
              style: TextStyle(fontSize: 12, color: AppColors.textHint)),
        ],
      );

  Widget _buildWriteOffs() => _RecordCard(
        title: 'Write-Off',
        children: [
          for (final w in _writeOffs) ...[
            _InfoRow(
              w.reversedDate == null ? 'Amount' : 'Amount (reversed)',
              AppFormatters.formatCurrencyExact(w.amount),
              valueColor: w.reversedDate == null
                  ? AppColors.writtenOff
                  : AppColors.textSecondary,
            ),
            const SizedBox(height: 6),
            _InfoRow('Date', AppFormatters.formatDateTime(DateTime.parse(w.writeOffDate))),
            if (w.reversedDate != null) ...[
              const SizedBox(height: 6),
              _InfoRow('Reversed', AppFormatters.formatDateTime(DateTime.parse(w.reversedDate!))),
            ],
            const SizedBox(height: 6),
            _InfoRow('Reason', w.reason),
            if (w != _writeOffs.last) const Divider(height: 20),
          ],
        ],
      );

  Widget _buildServicesCard(Visit v) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Services', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          ...v.services.map((s) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(s.categoryNameSnapshot,
                    style: const TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (s.serviceTypeNameSnapshot != null &&
                          s.serviceTypeNameSnapshot!.isNotEmpty)
                        Text(s.serviceTypeNameSnapshot!,
                            style: const TextStyle(
                                fontSize: 10, color: AppColors.textHint)),
                      Text(s.isPackageItem ? '${s.serviceNameSnapshot} (Package)' : s.serviceNameSnapshot,
                          style: TextStyle(
                              fontSize: 13,
                              color: s.isPackageItem ? AppColors.accent : AppColors.textPrimary)),
                    ],
                  ),
                ),
                if (s.quantity > 1) Text('×${s.quantity} ', style: const TextStyle(fontSize: 12, color: AppColors.textHint)),
                Text(AppFormatters.formatCurrency(s.total),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              ],
            ),
          )),
          const Divider(height: 12),
          Row(children: [
            const Expanded(child: Text('Subtotal', style: TextStyle(color: AppColors.textSecondary, fontSize: 13))),
            Text(AppFormatters.formatCurrency(v.subtotal),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
          ]),
          if (v.discountAmount > 0) ...[
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: Text('${v.couponCode == null ? 'Discount' : 'Coupon ${v.couponCode}'} (${v.discountType == DiscountType.percent ? "${v.discountValue.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}%" : "fixed"})',
                style: const TextStyle(color: AppColors.success, fontSize: 13))),
              Text('- ${AppFormatters.formatCurrency(v.discountAmount)}',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.success)),
            ]),
          ],
          const Divider(height: 12),
          Row(children: [
            const Expanded(child: Text('TOTAL', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.textPrimary))),
            Text(AppFormatters.formatCurrency(v.finalTotal),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primary)),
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
        color: AppColors.accentLight.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.card_giftcard_rounded, size: 18, color: AppColors.accent),
              const SizedBox(width: 8),
              Expanded(child: Text(v.packageNameSnapshot ?? 'Package',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary))),
            ],
          ),
          const SizedBox(height: 10),
          _InfoRow('Actual Service Amount', AppFormatters.formatCurrency(v.packageNormalTotal ?? 0)),
          const SizedBox(height: 6),
          _InfoRow('Package Discount', '- ${AppFormatters.formatCurrency(v.packageDiscount ?? 0)}',
            valueColor: AppColors.success),
          const SizedBox(height: 6),
          _InfoRow('Package Amount', AppFormatters.formatCurrency(v.packagePrice ?? 0),
            valueColor: AppColors.primary),
          if (additionalTotal > 0) ...[
            const SizedBox(height: 6),
            _InfoRow('Additional Services', AppFormatters.formatCurrency(additionalTotal)),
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
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          _InfoRow('Bill Total', AppFormatters.formatCurrency(v.finalTotal)),
          const SizedBox(height: 6),
          _InfoRow('Paid', AppFormatters.formatCurrency(v.totalPaid),
            valueColor: v.totalPaid > 0 ? AppColors.success : AppColors.textSecondary),
          const SizedBox(height: 6),
          _InfoRow('Pending', AppFormatters.formatCurrency(v.pendingAmount),
            valueColor: v.pendingAmount > 0 ? AppColors.error : AppColors.textSecondary),
        ],
      ),
    );
  }

  Widget _buildPaymentHistory(Visit v) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Payment History', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          ...v.payments.map((p) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Icon(Icons.payments_rounded, size: 16,
                    color: p.isCancelled ? AppColors.textHint : AppColors.success),
                const SizedBox(width: 8),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.paymentMethod.label,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                    Text(AppFormatters.formatDateTime(DateTime.parse(p.paymentDate)),
                      style: const TextStyle(fontSize: 11, color: AppColors.textHint)),
                    if (p.isCancelled)
                      Text('Cancelled: ${p.cancelReason ?? ''}',
                        style: const TextStyle(fontSize: 11, color: AppColors.error)),
                  ],
                )),
                Text(AppFormatters.formatCurrency(p.amount),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                    color: p.isCancelled ? AppColors.textHint : AppColors.success,
                    decoration: p.isCancelled ? TextDecoration.lineThrough : null)),
                if (!p.isCancelled && !v.isCancelled)
                  PopupMenuButton<Future<bool> Function(BuildContext, Payment)>(
                    tooltip: 'Change payment',
                    icon: const Icon(Icons.more_vert_rounded, size: 18, color: AppColors.textHint),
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
              foregroundColor: AppColors.writtenOff,
              side: const BorderSide(color: AppColors.writtenOff),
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

class _RecordCard extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _RecordCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      );
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow(this.label, this.value, {this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))),
        const SizedBox(width: 12),
        Flexible(child: Text(value, textAlign: TextAlign.end,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
            color: valueColor ?? AppColors.textPrimary))),
      ],
    );
  }
}
