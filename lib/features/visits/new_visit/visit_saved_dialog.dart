import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/customer_models.dart';
import '../../../core/models/visit_models.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_widgets.dart';

/// Confirms that [visit] was saved as [visitId] and offers what to do next.
/// [context] is that of the New Visit screen, which each choice replaces.
void showVisitSavedDialog(BuildContext context, int visitId, Visit visit, Customer customer) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: AppColors.successLight, shape: BoxShape.circle),
              child: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 40),
            ),
            const SizedBox(height: 16),
            const Text(
              'Visit Saved!',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            _Row('Customer', customer.name),
            _Row('Total', AppFormatters.formatCurrency(visit.finalTotal)),
            _Row('Paid', AppFormatters.formatCurrency(visit.totalPaid)),
            if (visit.pendingAmount > 0)
              _Row(
                'Pending',
                AppFormatters.formatCurrency(visit.pendingAmount),
                valueColor: AppColors.error,
              ),
            const SizedBox(height: 4),
            PaymentStatusBadge(status: visit.paymentStatus),
            const SizedBox(height: 20),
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
                onPressed: () => _share(context, visit, customer),
                icon: const Icon(Icons.share_rounded),
                label: const Text('Share on WhatsApp'),
              ),
            ),
            const SizedBox(height: 8),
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
              child: const Text('Done', style: TextStyle(color: AppColors.textSecondary)),
            ),
          ],
        ),
      ),
    ),
  );
}

String _message(BuildContext context, Visit visit, Customer customer) {
  final customerName = customer.name.trim();
  final parlourName = context.read<SettingsProvider>().parlourName.trim();
  final opening = customerName.isNotEmpty
      ? 'Hi $customerName, thank you for visiting ${parlourName.isNotEmpty ? parlourName : 'us'}!'
      : 'Thank you for visiting ${parlourName.isNotEmpty ? parlourName : 'us'}!';

  final lines = visit.services.map((item) {
    final quantitySuffix = item.quantity > 1 ? ' ×${item.quantity}' : '';
    return '• ${item.serviceNameSnapshot}$quantitySuffix — ${AppFormatters.formatCurrency(item.total)}';
  });

  final buffer = StringBuffer()
    ..writeln(opening)
    ..writeln('Your visit summary:')
    ..writeln(lines.join('\n'))
    ..writeln('Total: ${AppFormatters.formatCurrency(visit.finalTotal)}');

  if (visit.pendingAmount > 0) {
    buffer.writeln('Pending: ${AppFormatters.formatCurrency(visit.pendingAmount)}');
  }

  buffer.write('See you again soon!');
  return buffer.toString();
}

Future<void> _share(BuildContext context, Visit visit, Customer customer) async {
  try {
    await SharePlus.instance.share(
        ShareParams(text: _message(context, visit, customer), subject: 'Visit Summary'));
  } catch (e) {
    debugPrint('Sharing a bill failed: $e');
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('The bill could not be shared. Please try again.')),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _Row(this.label, this.value, {this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
