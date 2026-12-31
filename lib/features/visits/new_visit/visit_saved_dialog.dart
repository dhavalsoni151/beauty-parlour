import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/customer_models.dart';
import '../../../core/models/visit_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/utils/bill_share.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'review_button.dart';
import '../../../shared/widgets/design.dart';

/// Confirms that [visit] was saved as [visitId] and offers what to do next.
/// [context] is that of the New Visit screen, which each choice replaces.
void showVisitSavedDialog(BuildContext context, int visitId, Visit visit, Customer customer) {
  var shares = 0;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.large)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: ctx.colors.successTint,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check_circle_rounded, color: ctx.colors.success, size: 40),
            ),
            const SizedBox(height: 16),
            Text(tr('Bill Saved'), style: ctx.text.title),
            const SizedBox(height: 12),
            ValueRow(tr('Customer'), customer.name),
            ValueRow(tr('Total'), AppFormatters.formatCurrency(visit.finalTotal)),
            ValueRow(tr('Paid'), AppFormatters.formatCurrency(visit.totalPaid)),
            if (visit.pendingAmount > 0)
              ValueRow(
                tr('Still to pay'),
                AppFormatters.formatCurrency(visit.pendingAmount),
                color: ctx.colors.error,
              ),
            const SizedBox(height: 4),
            PaymentStatusBadge(status: visit.paymentStatus),
            const SizedBox(height: 24),
            // Action buttons
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.pushReplacement('/new-visit');
                },
                child: Text(tr('New Visit')),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await showShareBill(ctx, visitId);
                  // A review may have been asked for with the bill.
                  if (ctx.mounted) setState(() => shares++);
                },
                icon: const Icon(Icons.share_rounded),
                label: Text(tr('Share Bill')),
              ),
            ),
            const SizedBox(height: 8),
            ReviewButton(key: ValueKey(shares), customer: customer),
            ButtonRow([
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.pushReplacement('/visit/$visitId');
                },
                child: Text(tr('View Bill')),
              ),
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.pushReplacement('/customer/${customer.id}/profile');
                },
                child: Text(tr('Customer')),
              ),
            ]),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.go('/customers');
              },
              child: Text(tr('Done')),
            ),
          ],
        ),
      ),
    )),
  );
}
