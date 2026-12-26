import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bill_math.dart';
import '../../core/utils/formatters.dart';

/// Asks for a payment on [visit] and records it. Returns once the bill may have
/// changed, so the caller can reload it; false means the user cancelled.
///
/// Both dialogs here close before saving, so tapping twice can't save twice.
Future<bool> showReceivePaymentDialog(BuildContext context, Visit visit) async {
  final provider = context.read<VisitProvider>();
  final messenger = ScaffoldMessenger.of(context);
  var amountText = amountToClear(visit.pendingAmount).toStringAsFixed(0);
  var method = PaymentMethod.cash;
  final formKey = GlobalKey<FormState>();

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Receive Payment'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${visit.customerName ?? 'Unknown'} • '
              'Pending: ${AppFormatters.formatCurrencyExact(visit.pendingAmount)}',
              style: const TextStyle(
                  fontSize: 14, color: AppColors.error, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: amountText,
              decoration: const InputDecoration(labelText: 'Amount *', prefixText: '₹ '),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: validatePayment,
              onChanged: (v) => amountText = v,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<PaymentMethod>(
              initialValue: method,
              decoration: const InputDecoration(labelText: 'Payment Method'),
              items: PaymentMethodX.all
                  .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                  .toList(),
              onChanged: (m) => method = m!,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () {
            if (formKey.currentState!.validate()) _confirm(ctx);
          },
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;

  await _save(messenger, 'The payment could not be saved. Please try again.', () async {
    final recorded =
        await provider.receivePayment(visit.id!, double.parse(amountText), method);
    return recorded == 0
        ? 'This bill is already fully paid. No payment was added.'
        : null;
  });
  return true;
}

/// Asks for a reason and writes off the balance of [visit]. See
/// [showReceivePaymentDialog] for the return value.
Future<bool> showWriteOffDialog(BuildContext context, Visit visit) async {
  final provider = context.read<VisitProvider>();
  final messenger = ScaffoldMessenger.of(context);
  var reason = '';
  final formKey = GlobalKey<FormState>();

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Write Off'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Write off ${AppFormatters.formatCurrencyExact(visit.pendingAmount)} '
              'pending from ${visit.customerName ?? 'Unknown'}?',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextFormField(
              decoration: const InputDecoration(labelText: 'Reason *'),
              maxLines: 2,
              autofocus: true,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Please enter a reason' : null,
              onChanged: (v) => reason = v,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () {
            if (formKey.currentState!.validate()) _confirm(ctx);
          },
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.writtenOff),
          child: const Text('Write Off'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;

  await _save(messenger, 'The write-off could not be saved. Please try again.', () async {
    await provider.writeOffVisit(visit.id!, reason.trim());
    return null;
  });
  return true;
}

/// Closes the dialog, ignoring a second tap that arrives while it is closing.
void _confirm(BuildContext dialog) {
  if (ModalRoute.of(dialog)?.isCurrent ?? false) Navigator.pop(dialog, true);
}

/// Runs [action] and shows the message it returns, or the reason it failed.
Future<void> _save(ScaffoldMessengerState messenger, String failure,
    Future<String?> Function() action) async {
  String? message;
  try {
    message = await action();
  } on BillException catch (e) {
    message = e.message;
  } catch (e) {
    debugPrint('Saving a bill change failed: $e');
    message = failure;
  }
  if (message != null) {
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}
