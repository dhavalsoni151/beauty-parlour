import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bill_math.dart';
import '../../core/utils/formatters.dart';
import 'upi_payment_code.dart';
import 'load_and_save.dart';

/// Asks for a payment on [visit] and records it. Returns once the bill may have
/// changed, so the caller can reload it; false means the user cancelled.
///
/// The dialogs here close before saving, so tapping twice can't save twice.
Future<bool> showReceivePaymentDialog(BuildContext context, Visit visit) async {
  final provider = context.read<VisitProvider>();
  final messenger = ScaffoldMessenger.of(context);
  var amountText = amountToClear(visit.pendingAmount).toStringAsFixed(0);
  var method = context.read<SettingsProvider>().defaultPaymentMethod;
  final formKey = GlobalKey<FormState>();

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Receive Payment'),
      scrollable: true,
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${visit.customerName ?? 'Unknown'} • '
              'Still to pay: ${AppFormatters.formatCurrencyExact(visit.pendingAmount)}',
              style: context.text.row.copyWith(color: context.colors.error),
            ),
            const SizedBox(height: 12),
            _PaymentFields(
              amount: amountText,
              method: method,
              onAmount: (v) => amountText = v,
              onMethod: (m) => method = m,
              upiNote: 'Bill ${visit.id}',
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
    if (recorded == 0) return 'This bill is already fully paid. No payment was added.';
    feelSaved();
    return '${AppFormatters.formatCurrencyExact(recorded)} received from '
        '${visit.customerName ?? 'the customer'}';
  });
  return true;
}

/// Asks for a reason and writes off the balance of [visit]. See
/// [showReceivePaymentDialog] for the return value.
Future<bool> showWriteOffDialog(BuildContext context, Visit visit) async {
  final provider = context.read<VisitProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final reason = await _askReason(
    context,
    title: 'Write Off',
    message: 'Write off ${AppFormatters.formatCurrencyExact(visit.pendingAmount)} '
        'still to be paid by ${visit.customerName ?? 'Unknown'}?',
    confirm: 'Write Off',
  );
  if (reason == null) return false;

  await _save(messenger, 'The write-off could not be saved. Please try again.', () async {
    await provider.writeOffVisit(visit.id!, reason);
    return '${AppFormatters.formatCurrencyExact(visit.pendingAmount)} written off';
  });
  return true;
}

/// Asks for a reason and cancels [visit]. See [showReceivePaymentDialog] for
/// the return value.
Future<bool> showCancelVisitDialog(BuildContext context, Visit visit) async {
  final provider = context.read<VisitProvider>();
  final appointments = context.read<AppointmentProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final reason = await _askReason(
    context,
    title: 'Cancel This Bill?',
    message: 'The bill stays in the history but is left out of all totals. '
        'This cannot be undone.'
        '${visit.totalPaid > 0 ? '\n\n${AppFormatters.formatCurrencyExact(visit.totalPaid)} '
            'recorded as paid will no longer count as collected. Return it to '
            'the customer if you received it.' : ''}',
    confirm: 'Cancel Bill',
  );
  if (reason == null) return false;

  await _save(messenger, 'The bill could not be cancelled. Please try again.', () async {
    final appointmentId = await provider.cancelVisit(visit.id!, reason);
    if (appointmentId == null) return 'Bill cancelled';
    // The bill is already cancelled, so a failure here must not hide that.
    try {
      await appointments.onReopened(appointmentId);
    } catch (e) {
      debugPrint('Refreshing appointments failed: $e');
    }
    return 'Bill cancelled. Its appointment is booked again.';
  });
  return true;
}

/// Asks for a reason and cancels [payment]. See [showReceivePaymentDialog] for
/// the return value.
Future<bool> showCancelPaymentDialog(BuildContext context, Payment payment) async {
  final provider = context.read<VisitProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final amount = AppFormatters.formatCurrencyExact(payment.amount);
  final reason = await _askReason(
    context,
    title: 'Cancel This Payment?',
    message: 'This bill will have $amount more to pay. '
        'The cancelled payment stays in the history.',
    confirm: 'Cancel Payment',
  );
  if (reason == null) return false;

  await _save(messenger, 'The payment could not be cancelled. Please try again.', () async {
    await provider.cancelPayment(payment.id!, reason);
    return 'Payment cancelled';
  });
  return true;
}

/// Asks for the right amount and method of [payment], and a reason. See
/// [showReceivePaymentDialog] for the return value.
Future<bool> showCorrectPaymentDialog(BuildContext context, Payment payment) async {
  final provider = context.read<VisitProvider>();
  final messenger = ScaffoldMessenger.of(context);
  var amountText = payment.amount.toStringAsFixed(0);
  var method = payment.paymentMethod;
  var reason = '';
  final formKey = GlobalKey<FormState>();

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Correct Payment'),
      scrollable: true,
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PaymentFields(
              amount: amountText,
              method: method,
              onAmount: (v) => amountText = v,
              onMethod: (m) => method = m,
            ),
            const SizedBox(height: 12),
            _ReasonField(onChanged: (v) => reason = v),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
        ElevatedButton(
          onPressed: () {
            if (formKey.currentState!.validate()) _confirm(ctx);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;

  await _save(messenger, 'The payment could not be corrected. Please try again.', () async {
    await provider.correctPayment(
        payment.id!, reason.trim(), double.parse(amountText), method);
    return 'Payment corrected';
  });
  return true;
}

/// Returns the reason entered, or null if the user went back.
Future<String?> _askReason(BuildContext context,
    {required String title, required String message, required String confirm}) async {
  var reason = '';
  final formKey = GlobalKey<FormState>();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      scrollable: true,
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, style: context.text.body),
            const SizedBox(height: 12),
            _ReasonField(autofocus: true, onChanged: (v) => reason = v),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
        ElevatedButton(
          onPressed: () {
            if (formKey.currentState!.validate()) _confirm(ctx);
          },
          style: ElevatedButton.styleFrom(backgroundColor: context.colors.textSecondary),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return confirmed == true ? reason.trim() : null;
}

class _ReasonField extends StatelessWidget {
  final ValueChanged<String> onChanged;
  final bool autofocus;
  const _ReasonField({required this.onChanged, this.autofocus = false});

  @override
  Widget build(BuildContext context) => TextFormField(
        decoration: const InputDecoration(labelText: 'Reason *'),
        maxLines: 2,
        autofocus: autofocus,
        validator: (v) =>
            v == null || v.trim().isEmpty ? 'Please enter a reason' : null,
        onChanged: onChanged,
      );
}

class _PaymentFields extends StatefulWidget {
  final String amount;
  final PaymentMethod method;
  final ValueChanged<String> onAmount;
  final ValueChanged<PaymentMethod> onMethod;

  /// Set when the customer pays now, to show a UPI code with this note.
  final String? upiNote;
  const _PaymentFields({
    required this.amount,
    required this.method,
    required this.onAmount,
    required this.onMethod,
    this.upiNote,
  });

  @override
  State<_PaymentFields> createState() => _PaymentFieldsState();
}

class _PaymentFieldsState extends State<_PaymentFields> {
  late var _amount = widget.amount;
  late var _method = widget.method;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            initialValue: _amount,
            decoration: const InputDecoration(labelText: 'Amount *', prefixText: '₹ '),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: validatePayment,
            onChanged: (v) {
              setState(() => _amount = v);
              widget.onAmount(v);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<PaymentMethod>(
            isExpanded: true,
            initialValue: _method,
            decoration: const InputDecoration(labelText: 'Payment Method'),
            items: PaymentMethodX.all
                .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                .toList(),
            onChanged: (m) {
              setState(() => _method = m!);
              widget.onMethod(m!);
            },
          ),
          if (widget.upiNote case final note? when _method == PaymentMethod.upi) ...[
            const SizedBox(height: 16),
            UpiPaymentCode(amount: double.tryParse(_amount) ?? 0, note: note),
          ],
        ],
      );
}

/// Closes the dialog, ignoring a second tap that arrives while it is closing.
void _confirm(BuildContext dialog) {
  if (ModalRoute.of(dialog)?.isCurrent ?? false) Navigator.pop(dialog, true);
}

/// Runs [action] and shows the message it returns, or the reason it failed.
Future<void> _save(ScaffoldMessengerState messenger, String failure,
    Future<String> Function() action) async {
  String message;
  try {
    message = await action();
  } on BillException catch (e) {
    message = e.message;
  } catch (e) {
    debugPrint('Saving a bill change failed: $e');
    message = failure;
  }
  messenger.say(message);
}
