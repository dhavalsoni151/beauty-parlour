import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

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
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.large)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.successLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 40),
            ),
            const SizedBox(height: 16),
            const Text('Visit Saved!', style: AppText.title),
            const SizedBox(height: 12),
            ValueRow('Customer', customer.name),
            ValueRow('Total', AppFormatters.formatCurrency(visit.finalTotal)),
            ValueRow('Paid', AppFormatters.formatCurrency(visit.totalPaid)),
            if (visit.pendingAmount > 0)
              ValueRow(
                'Pending',
                AppFormatters.formatCurrency(visit.pendingAmount),
                color: AppColors.error,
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
                child: const Text('New Visit'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => showShareBill(ctx, visitId),
                icon: const Icon(Icons.share_rounded),
                label: const Text('Share Bill'),
              ),
            ),
            const SizedBox(height: 8),
            ReviewButton(customer: customer),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.pushReplacement('/visit/$visitId');
                    },
                    child: const Text('View Bill'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.pushReplacement('/customer/${customer.id}/profile');
                    },
                    child: const Text('Customer'),
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.go('/customers');
              },
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    ),
  );
}
