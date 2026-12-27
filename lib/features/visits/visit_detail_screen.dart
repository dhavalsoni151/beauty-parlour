import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/database/database.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/formatters.dart';
import '../../shared/utils/bill_share.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/bill_dialogs.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';
import '../photos/visit_photos.dart';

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
    if (!isReady) {
      return Scaffold(appBar: AppBar(), body: whenLoaded(() => const SizedBox()));
    }
    if (_visit == null) return const Scaffold(body: Center(child: Text('Bill not found')));
    final v = _visit!;

    return Scaffold(
      backgroundColor: context.colors.background,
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
                showMessage(context, VisitDao.writtenOffMessage);
                return;
              }
              final updated = await context.push<bool>('/new-visit?editVisitId=${v.id}');
              if (updated == true) _loadVisit();
            },
            icon: const Icon(Icons.edit_rounded, size: 20),
            tooltip: 'Edit bill',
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
          if (context.shows(AppFeature.photos)) VisitPhotos(v),
          // Rarely needed, so below everything else.
          if (_canReceive(v))
            TextButton.icon(
              onPressed: () => _changeBill(showWriteOffDialog(context, v)),
              icon: const Icon(Icons.money_off_rounded, size: 20),
              label: const Text('Write Off'),
              style: TextButton.styleFrom(foregroundColor: context.colors.textSecondary),
            ),
          if (_isWrittenOff && !v.isCancelled)
            TextButton.icon(
              onPressed: () => _confirmReverseWriteOff(v),
              icon: const Icon(Icons.undo_rounded, size: 20),
              label: const Text('Reverse Write-Off'),
              style: TextButton.styleFrom(foregroundColor: context.colors.textSecondary),
            ),
          if (!v.isCancelled)
            TextButton.icon(
              onPressed: () => _changeBill(showCancelVisitDialog(context, v)),
              icon: const Icon(Icons.cancel_rounded, size: 20),
              label: const Text('Cancel This Bill'),
              style: TextButton.styleFrom(foregroundColor: context.colors.error),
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
                Text('Total', style: context.text.body),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(AppFormatters.formatCurrency(v.finalTotal), style: context.text.amount),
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
              ], colors: {1: context.colors.error}),
            ),
        ],
      );

  Widget _buildCancelledCard(Visit v) => _record(
        context, title: 'Why It Was Cancelled',
        children: [
          if (v.cancelledDate != null)
            ValueRow('Date', AppFormatters.formatDateTime(DateTime.parse(v.cancelledDate!))),
          const SizedBox(height: 8),
          ValueRow('Reason', v.cancelReason ?? ''),
          const SizedBox(height: 8),
          Text('This bill is not counted in any total.',
              style: context.text.label),
        ],
      );

  Widget _buildWriteOffs() => _record(
        context, title: 'Write-Off',
        children: [
          for (final w in _writeOffs) ...[
            ValueRow(
              w.reversedDate == null ? 'Amount' : 'Amount (reversed)',
              AppFormatters.formatCurrencyExact(w.amount),
              color: context.colors.textSecondary,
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

  Widget _line(String name, String detail, double total) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: BesideOrBelow(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: context.text.row),
              Text(detail, style: context.text.label),
            ],
          ),
          Text(AppFormatters.formatCurrency(total), style: context.text.row),
        ),
      );

  Widget _buildServicesCard(Visit v) => _record(
        context,
        title: v.products.isEmpty
            ? 'Services'
            : v.services.isEmpty
                ? 'Products'
                : 'Services and Products',
        children: [
          for (final s in v.services)
            _line(
              s.serviceNameSnapshot,
              [
                s.categoryNameSnapshot,
                s.serviceTypeNameSnapshot ?? '',
                if (s.isPackageItem) 'in the package',
                if (s.quantity > 1) '×${s.quantity}',
                if (s.staffName != null) 'by ${s.staffName}',
              ].where((t) => t.isNotEmpty).join(', '),
              s.total,
            ),
          for (final p in v.products)
            _line(p.name, 'Product${p.quantity > 1 ? ', ×${p.quantity}' : ''}', p.total),
          if (v.discountAmount > 0 || v.rewardUsed > 0) ...[
            const Divider(height: AppSpace.l),
            ValueRow('Subtotal', AppFormatters.formatCurrency(v.subtotal)),
            if (v.discountAmount > 0) ValueRow(
              '${v.couponCode == null ? 'Discount' : 'Coupon ${v.couponCode}'} (${v.discountType == DiscountType.percent ? "${v.discountValue.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}%" : "fixed"})',
              '- ${AppFormatters.formatCurrency(v.discountAmount)}',
              color: context.colors.success,
            ),
            if (v.rewardUsed > 0)
              ValueRow('Loyalty reward', '- ${AppFormatters.formatCurrency(v.rewardUsed)}',
                  color: context.colors.success),
          ],
          const Divider(height: AppSpace.l),
          ValueRow('Total', AppFormatters.formatCurrency(v.finalTotal), isTotal: true),
          if (v.isInvoice)
            Text(
              'Invoice ${v.invoiceNumber}, with ${AppFormatters.formatCurrencyExact(v.gstTotal)} GST',
              style: context.text.label,
            ),
          if (v.rewardEarned > 0 && !v.isCancelled && !_isWrittenOff)
            Text(
              v.paymentStatus == PaymentStatus.paid
                  ? 'Earned a reward of ${AppFormatters.formatCurrency(v.rewardEarned)}'
                  : 'Earns a reward of ${AppFormatters.formatCurrency(v.rewardEarned)} once paid',
              style: context.text.label,
            ),
        ],
      );

  /// How the package changed the bill.
  Widget _buildPackageCard(Visit v) {
    final additionalTotal = v.subtotal - (v.packagePrice ?? 0);
    return _record(
      context, title: v.packageNameSnapshot ?? 'Package',
      children: [
        ValueRow('Services on their own',
            AppFormatters.formatCurrency(v.packageNormalTotal ?? 0)),
        ValueRow('Package discount', '- ${AppFormatters.formatCurrency(v.packageDiscount ?? 0)}',
            color: context.colors.success),
        ValueRow('Package price', AppFormatters.formatCurrency(v.packagePrice ?? 0)),
        if (additionalTotal > 0)
          ValueRow(v.products.isEmpty ? 'Other services' : 'Everything else', AppFormatters.formatCurrency(additionalTotal)),
      ],
    );
  }

  Widget _paymentAmount(Payment p) => Text(
        AppFormatters.formatCurrency(p.amount),
        style: p.isCancelled
            ? context.text.row.copyWith(
                color: context.colors.textSecondary, decoration: TextDecoration.lineThrough)
            : context.text.row,
      );

  Widget _buildPayments(Visit v) => _record(
        context, title: 'Payments',
        children: [
          for (final p in v.payments)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.label, style: context.text.row),
                      if (context.hasLargeText) _paymentAmount(p),
                      Text(AppFormatters.formatDateTime(DateTime.parse(p.paymentDate)),
                          style: context.text.label),
                      if (p.isCancelled)
                        Text('Cancelled: ${p.cancelReason ?? ''}',
                            style: context.text.label.copyWith(color: context.colors.error)),
                    ],
                  ),
                ),
                if (!context.hasLargeText) _paymentAmount(p),
                if (!p.isCancelled && !v.isCancelled)
                  PopupMenuButton<Future<bool> Function(BuildContext, Payment)>(
                    tooltip: 'Change payment',
                    icon: Icon(Icons.more_vert_rounded,
                        size: 20, color: context.colors.textSecondary),
                    onSelected: (show) => _changeBill(show(context, p)),
                    itemBuilder: (_) => [
                      if (!p.isPrepaid)
                        const PopupMenuItem(
                            value: showCorrectPaymentDialog, child: Text('Correct payment')),
                      const PopupMenuItem(value: showCancelPaymentDialog, child: Text('Cancel payment')),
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
            ? 'This bill will have ${AppFormatters.formatCurrency(balance)} still to pay again.'
            : 'This bill is fully paid, so nothing will be left to pay.'),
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
    messenger.say(message);
    if (mounted) await _loadVisit();
  }
}

Widget _record(BuildContext context, {required String title, required List<Widget> children}) => AppCard(children: [
      Text(title, style: context.text.heading),
      const SizedBox(height: 8),
      ...children,
    ]);
