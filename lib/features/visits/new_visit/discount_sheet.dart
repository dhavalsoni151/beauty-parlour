import 'package:flutter/material.dart';

import '../../../core/models/app_feature.dart';
import '../../../core/models/visit_models.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/amount_field.dart';
import '../../../shared/widgets/design.dart';
import '../../coupons/coupon_dialog.dart';
import '../bill_draft.dart';

/// Lets the user type a discount or use a coupon. [onChanged] is called after
/// every change to [bill].
Future<void> showDiscountSheet(
  BuildContext context, {
  required BillDraft bill,
  required DateTime visitDate,
  required VoidCallback onChanged,
}) => showAppSheet(
  context,
  title: 'Discount',
  builder: (_) => _DiscountForm(bill, visitDate, onChanged),
);

class _DiscountForm extends StatefulWidget {
  final BillDraft bill;
  final DateTime visitDate;
  final VoidCallback onChanged;
  const _DiscountForm(this.bill, this.visitDate, this.onChanged);

  @override
  State<_DiscountForm> createState() => _DiscountFormState();
}

class _DiscountFormState extends State<_DiscountForm> {
  void _change(VoidCallback change) {
    setState(change);
    widget.onChanged();
  }

  Future<void> _applyCoupon() async {
    final coupon = await showApplyCouponDialog(
      context,
      date: widget.visitDate,
      subtotal: widget.bill.discountable,
    );
    if (coupon == null || !mounted) return;
    _change(() => widget.bill.applyCoupon(coupon));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bill = widget.bill;
    final isPercent = bill.discountType == DiscountType.percent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<DiscountType>(
          segments: const [
            ButtonSegment(value: DiscountType.fixed, label: Text('Rupees')),
            ButtonSegment(value: DiscountType.percent, label: Text('Percent')),
          ],
          selected: {bill.discountType},
          onSelectionChanged: (choice) => _change(() => bill.setDiscountType(choice.first)),
        ),
        const SizedBox(height: AppSpace.m),
        AmountField(
          key: ValueKey(bill.discountType),
          label: 'Discount',
          isPercent: isPercent,
          amount: bill.discountValue,
          max: isPercent ? 100 : bill.discountable,
          limitMessage:
              '${bill.products.isEmpty ? 'The services come' : 'The bill comes'} to ${AppFormatters.formatCurrency(bill.discountable)}, '
              'so the discount can\'t be more.',
          onChanged: (value) => _change(() => bill.setDiscount(value)),
        ),
        const SizedBox(height: AppSpace.m),
        if (bill.lines.isNotEmpty)
          ValueRow('Services', AppFormatters.formatCurrency(bill.servicesTotal)),
        if (bill.products.isNotEmpty)
          ValueRow('Products', AppFormatters.formatCurrency(bill.productsTotal)),
        if (bill.discountable < bill.subtotal)
          ValueRow('Of which package sessions',
              AppFormatters.formatCurrency(bill.subtotal - bill.discountable)),
        ValueRow(
          'Discount',
          '- ${AppFormatters.formatCurrency(bill.discountAmount)}',
          color: context.colors.success,
        ),
        ValueRow('To pay', AppFormatters.formatCurrency(bill.total), isTotal: true),
        const SizedBox(height: AppSpace.m),
        if (context.shows(AppFeature.coupons)) ...[
          OutlinedButton.icon(
            onPressed: _applyCoupon,
            icon: const Icon(Icons.local_offer_rounded, size: 20),
            label: const Text('Apply Coupon'),
          ),
          const SizedBox(height: AppSpace.s),
        ],
        ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
      ],
    );
  }
}
