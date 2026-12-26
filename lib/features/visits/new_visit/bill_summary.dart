import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/models/app_feature.dart';
import '../../../core/models/visit_models.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bill_math.dart';
import '../../../core/utils/formatters.dart';
import '../../coupons/coupon_dialog.dart';
import '../bill_draft.dart';

/// The services on the bill, the discount and the total.
class BillSummary extends StatefulWidget {
  final BillDraft bill;
  final DateTime visitDate;
  final VoidCallback onChanged;
  final VoidCallback onProceed;
  const BillSummary({
    super.key,
    required this.bill,
    required this.visitDate,
    required this.onChanged,
    required this.onProceed,
  });

  @override
  State<BillSummary> createState() => _BillSummaryState();
}

class _BillSummaryState extends State<BillSummary> {
  late final _discountCtrl = TextEditingController(text: _discountText);

  String get _discountText {
    final value = widget.bill.discountValue;
    if (value == 0 || widget.bill.coupon != null) return '';
    final whole = widget.bill.discountType == DiscountType.fixed || value == value.roundToDouble();
    return whole ? value.toStringAsFixed(0) : '$value';
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    super.dispose();
  }

  Future<void> _applyCoupon() async {
    final coupon = await showApplyCouponDialog(
      context,
      date: widget.visitDate,
      subtotal: widget.bill.subtotal,
    );
    if (coupon == null || !mounted) return;
    _discountCtrl.clear();
    _change(() => widget.bill.applyCoupon(coupon));
  }

  void _change(VoidCallback change) {
    change();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final bill = widget.bill;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: context.brandColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bill Summary',
            style: AppText.row,
          ),
          const SizedBox(height: 12),
          if (bill.package != null)
            _PackageBlock(bill: bill, onRemove: () => _change(bill.removePackage)),
          ...bill.lines.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.isPackageItem ? '${item.service.name} (Package)' : item.service.name,
                      style: AppText.body.copyWith(color: item.isPackageItem ? AppColors.warning : AppColors.textSecondary),
                    ),
                  ),
                  if (item.quantity > 1)
                    Text(
                      '×${item.quantity} ',
                      style: AppText.label,
                    ),
                  Text(
                    AppFormatters.formatCurrency(item.total),
                    style: AppText.row,
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 16),
          if (bill.coupon case final coupon?)
            Row(
              children: [
                const Icon(Icons.local_offer_rounded, size: 16, color: AppColors.success),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Coupon ${coupon.code} (${coupon.offer})',
                    style: AppText.body.copyWith(color: AppColors.success),
                  ),
                ),
                Text(
                  '- ${AppFormatters.formatCurrency(bill.discountAmount)}',
                  style: AppText.row.copyWith(color: AppColors.success),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textSecondary),
                  tooltip: 'Remove Coupon',
                  onPressed: () => _change(bill.removeCoupon),
                ),
              ],
            )
          else ...[
            Row(
              children: [
                Text('Discount', style: AppText.body.copyWith(color: AppColors.success)),
                const SizedBox(width: 8),
                _DiscountTypeToggle(
                  type: bill.discountType,
                  onChanged: (t) {
                    _discountCtrl.clear();
                    _change(() => bill.setDiscountType(t));
                  },
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: TextField(
                      controller: _discountCtrl,
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: bill.discountType == DiscountType.percent,
                      ),
                      inputFormatters: [
                        if (bill.discountType == DiscountType.percent)
                          percentInputFormatter
                        else
                          FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: InputDecoration(
                        hintText: bill.discountType == DiscountType.percent ? '0%' : '₹0',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                        isDense: true,
                      ),
                      onChanged: (v) {
                        final val = double.tryParse(v) ?? 0;
                        _change(() => bill.setDiscount(val));
                        if (bill.discountType == DiscountType.fixed && val > bill.subtotal) {
                          _discountCtrl.text = bill.subtotal.toStringAsFixed(0);
                          _discountCtrl.selection = TextSelection.collapsed(
                            offset: _discountCtrl.text.length,
                          );
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '- ${AppFormatters.formatCurrency(bill.discountAmount)}',
                  style: AppText.row.copyWith(color: AppColors.success),
                ),
              ],
            ),
            if (context.shows(AppFeature.coupons))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _applyCoupon,
                  icon: const Icon(Icons.local_offer_rounded, size: 16),
                  label: const Text('Apply Coupon'),
                ),
              ),
          ],
          const Divider(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'TOTAL',
                  style: AppText.heading,
                ),
              ),
              Text(
                AppFormatters.formatCurrency(bill.total),
                style: AppText.title.copyWith(color: context.brandColor),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: widget.onProceed,
              child: const Text('Proceed to Payment →'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PackageBlock extends StatelessWidget {
  final BillDraft bill;
  final VoidCallback onRemove;
  const _PackageBlock({required this.bill, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final package = bill.package!;
    final amounts = bill.packageAmounts(package);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warningLight.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.card_giftcard_rounded, size: 16, color: AppColors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  package.name,
                  style: AppText.row,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textSecondary),
                tooltip: 'Remove Package',
                onPressed: onRemove,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _row('Actual Service Amount', amounts.normal, strike: true),
          _row('Package Price', amounts.charged, color: context.brandColor, bold: true),
          _row('Package Discount', amounts.discount, color: AppColors.success),
          const Divider(height: 16),
        ],
      ),
    );
  }

  Widget _row(String label, double value, {bool strike = false, Color? color, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppText.label,
            ),
          ),
          Text(
            AppFormatters.formatCurrency(value),
            style: AppText.body.copyWith(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, color: color ?? AppColors.textPrimary, decoration: strike ? TextDecoration.lineThrough : null),
          ),
        ],
      ),
    );
  }
}

class _DiscountTypeToggle extends StatelessWidget {
  final DiscountType type;
  final ValueChanged<DiscountType> onChanged;

  const _DiscountTypeToggle({required this.type, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.small),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ToggleButton('₹', type == DiscountType.fixed, () => onChanged(DiscountType.fixed)),
          _ToggleButton('%', type == DiscountType.percent, () => onChanged(DiscountType.percent)),
        ],
      ),
    );
  }
}

class _ToggleButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ToggleButton(this.label, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 28,
        decoration: BoxDecoration(
          color: selected ? context.brandColor : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
        child: Center(
          child: Text(
            label,
            style: AppText.labelStrong.copyWith(color: selected ? Colors.white : AppColors.textSecondary),
          ),
        ),
      ),
    );
  }
}
