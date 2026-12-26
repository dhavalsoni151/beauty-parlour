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
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.l),
        children: [
          _buildSummary(v),
          const SizedBox(height: AppSpace.m),
          if (v.isCancelled) ...[
            _buildCancelledCard(v),
            const SizedBox(height: AppSpace.m),
          ],
          _buildServicesCard(v),
          const SizedBox(height: AppSpace.m),
          if (v.hasPackage) ...[
            _buildPackageCard(v),
            const SizedBox(height: AppSpace.m),
          ],
          if (v.payments.isNotEmpty) ...[
            _buildPayments(v),
            const SizedBox(height: AppSpace.m),
          ],
          if (_writeOffs.isNotEmpty) ...[
            _buildWriteOffs(),
            const SizedBox(height: AppSpace.m),
          ],
          // Rarely needed, so below everything else.
          if (_canReceive(v))
            TextButton.icon(
              onPressed: () => _changeBill(showWriteOffDialog(context, v)),
              icon: const Icon(Icons.money_off_rounded, size: 20),
              label: const Text('Write Off'),
              style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
            ),
          if (_isWrittenOff && !v.isCancelled)
            TextButton.icon(
              onPressed: () => _confirmReverseWriteOff(v),
              icon: const Icon(Icons.undo_rounded, size: 20),
              label: const Text('Reverse Write-Off'),
              style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
            ),
          if (!v.isCancelled)
            TextButton.icon(
              onPressed: () => _changeBill(showCancelVisitDialog(context, v)),
              icon: const Icon(Icons.cancel_outlined, size: 20),
              label: const Text('Cancel This Bill'),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
            ),
        ],
      ),
      bottomNavigationBar: v.isCancelled
          ? null
          : _canReceive(v)
              ? BottomActionBar(
                  label: 'Still to pay',
                  value: AppFormatters.formatCurrency(v.pendingAmount),
                  button: ElevatedButton(
                    onPressed: () => _changeBill(showReceivePaymentDialog(context, v)),
                    child: const Text('Receive Payment'),
                  ),
                )
              : BottomActionBar(
                  button: ElevatedButton.icon(
                    onPressed: () => showShareBill(context, v.id!),
                    icon: const Icon(Icons.share_rounded, size: 20),
                    label: const Text('Share Bill'),
                  ),
                ),
    );
  }

  bool _canReceive(Visit v) =>
      v.paymentStatus == PaymentStatus.pending || v.paymentStatus == PaymentStatus.partiallyPaid;

  /// Who, how much, and whether it is paid.
  Widget _buildSummary(Visit v) => AppCard(
        divided: true,
        children: [
          AppRow(
            leading: InitialsAvatar(v.customerName ?? ''),
            title: v.customerName ?? 'Unknown',
            subtitle: AppFormatters.formatDateTime(DateTime.parse(v.visitDate)),
            onTap: () => context.push('/customer/${v.customerId}/profile'),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Total', style: AppText.body),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(AppFormatters.formatCurrency(v.finalTotal), style: AppText.amount),
                ),
                const SizedBox(height: AppSpace.xs),
                PaymentStatusBadge(status: v.paymentStatus),
              ],
            ),
          ),
          if (v.pendingAmount > 0 && v.totalPaid > 0)
            Padding(
              padding: const EdgeInsets.all(AppSpace.l),
              child: Figures([
                ('Paid', AppFormatters.formatCurrency(v.totalPaid)),
                ('Still to pay', AppFormatters.formatCurrency(v.pendingAmount)),
              ], colors: const {1: AppColors.error}),
            ),
        ],
      );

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

  Widget _buildServicesCard(Visit v) => _record(
        title: 'Services',
        children: [
          for (final s in v.services)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.serviceNameSnapshot, style: AppText.row),
                        Text(
                          [
                            s.categoryNameSnapshot,
                            s.serviceTypeNameSnapshot ?? '',
                            if (s.isPackageItem) 'in the package',
                            if (s.quantity > 1) '×${s.quantity}',
                          ].where((t) => t.isNotEmpty).join(', '),
                          style: AppText.label,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.s),
                  Text(AppFormatters.formatCurrency(s.total), style: AppText.row),
                ],
              ),
            ),
          if (v.discountAmount > 0) ...[
            const Divider(height: AppSpace.l),
            ValueRow('Subtotal', AppFormatters.formatCurrency(v.subtotal)),
            ValueRow(
              '${v.couponCode == null ? 'Discount' : 'Coupon ${v.couponCode}'} (${v.discountType == DiscountType.percent ? "${v.discountValue.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}%" : "fixed"})',
              '- ${AppFormatters.formatCurrency(v.discountAmount)}',
              color: AppColors.success,
            ),
          ],
          const Divider(height: AppSpace.l),
          ValueRow('Total', AppFormatters.formatCurrency(v.finalTotal), isTotal: true),
        ],
      );

  /// How the package changed the bill.
  Widget _buildPackageCard(Visit v) {
    final additionalTotal = v.subtotal - (v.packagePrice ?? 0);
    return _record(
      title: v.packageNameSnapshot ?? 'Package',
      children: [
        ValueRow('Services on their own',
            AppFormatters.formatCurrency(v.packageNormalTotal ?? 0)),
        ValueRow('Package discount', '- ${AppFormatters.formatCurrency(v.packageDiscount ?? 0)}',
            color: AppColors.success),
        ValueRow('Package price', AppFormatters.formatCurrency(v.packagePrice ?? 0)),
        if (additionalTotal > 0)
          ValueRow('Other services', AppFormatters.formatCurrency(additionalTotal)),
      ],
    );
  }

  Widget _buildPayments(Visit v) => _record(
        title: 'Payments',
        children: [
          for (final p in v.payments)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.paymentMethod.label, style: AppText.row),
                      Text(AppFormatters.formatDateTime(DateTime.parse(p.paymentDate)),
                          style: AppText.label),
                      if (p.isCancelled)
                        Text('Cancelled: ${p.cancelReason ?? ''}',
                            style: AppText.label.copyWith(color: AppColors.error)),
                    ],
                  ),
                ),
                Text(
                  AppFormatters.formatCurrency(p.amount),
                  style: p.isCancelled
                      ? AppText.row.copyWith(
                          color: AppColors.textSecondary, decoration: TextDecoration.lineThrough)
                      : AppText.row,
                ),
                if (!p.isCancelled && !v.isCancelled)
                  PopupMenuButton<Future<bool> Function(BuildContext, Payment)>(
                    tooltip: 'Change payment',
                    icon: const Icon(Icons.more_vert_rounded,
                        size: 20, color: AppColors.textSecondary),
                    onSelected: (show) => _changeBill(show(context, p)),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: showCorrectPaymentDialog, child: Text('Correct payment')),
                      PopupMenuItem(value: showCancelPaymentDialog, child: Text('Cancel payment')),
                    ],
                  )
                else
                  const SizedBox(height: 48),
              ],
            ),
        ],
      );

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
