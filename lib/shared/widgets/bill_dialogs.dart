import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/prepaid.dart';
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
  final owed = amountToClear(visit.pendingAmount);
  var amountText = owed.toStringAsFixed(0);
  var method = context.read<SettingsProvider>().defaultPaymentMethod;
  var keepExtra = false;
  Prepaid? credit;
  try {
    credit = await PrepaidDao().getCredit(visit.customerId);
  } catch (e) {
    debugPrint('Finding credit failed: $e'); // any other method still works
  }
  if (!context.mounted) return false;
  final available = credit?.balance ?? 0;
  var useCredit = false;
  final formKey = GlobalKey<FormState>();

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      final extra = (double.tryParse(amountText) ?? 0) - owed;
      return AlertDialog(
        title: Text(tr('Receive Payment')),
        scrollable: true,
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('{customer} • '
                'Still to pay: {pendingAmount}',
                    {'customer': visit.customerName ?? tr('Unknown'), 'pendingAmount': AppFormatters.formatCurrencyExact(visit.pendingAmount)}),
                style: ctx.text.row.copyWith(color: ctx.colors.error),
              ),
              const SizedBox(height: 12),
              if (available >= 1)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Use credit of {available}',
                      {'available': AppFormatters.formatCurrency(available)})),
                  value: useCredit,
                  onChanged: (v) => setState(() => useCredit = v!),
                ),
              if (useCredit)
                Text(
                  tr('{math} '
                  'of the credit pays this bill.', {'math': AppFormatters.formatCurrency(math.min(available, visit.pendingAmount))}),
                  style: ctx.text.body,
                )
              else ...[
                _PaymentFields(
                  amount: amountText,
                  method: method,
                  onAmount: (v) => setState(() => amountText = v),
                  onMethod: (m) => method = m,
                  upiNote: 'Bill ${visit.id}',
                ),
                if (extra > 0)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(tr('Keep {extra} as credit',
                        {'extra': AppFormatters.formatCurrency(extra)})),
                    subtitle: Text(tr('Leave it off if you gave change')),
                    value: keepExtra,
                    onChanged: (v) => setState(() => keepExtra = v!),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) _confirm(ctx);
            },
            child: Text(tr('Confirm')),
          ),
        ],
      );
    }),
  );
  if (confirmed != true) return false;

  await _save(messenger, tr('The payment could not be saved. Please try again.'), () async {
    final entered = useCredit ? math.min(available, owed) : double.parse(amountText);
    final recorded = await provider.receivePayment(visit.id!, entered, method,
        prepaidId: useCredit ? credit!.id : null, keepExtra: keepExtra);
    if (recorded == 0) return tr('This bill is already fully paid. No payment was added.');
    feelSaved();
    final paid = AppFormatters.formatCurrencyExact(recorded);
    if (useCredit) return tr('{paid} paid from credit', {'paid': paid});
    final extra = entered - owed;
    final customer = visit.customerName ?? tr('the customer');
    return keepExtra && extra > 0
        ? tr('{paid} received from {customer}, and {extra} kept as credit', {
            'paid': paid,
            'customer': customer,
            'extra': AppFormatters.formatCurrency(extra),
          })
        : tr('{paid} received from {customer}', {'paid': paid, 'customer': customer});
  });
  return true;
}

/// Asks for an amount of money. Returns null if the user went back.
Future<({double amount, PaymentMethod method, String note})?> askMoney(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  double? initial,

  /// With [min] and [max] the same, the amount can't be changed.
  double? min,
  double? max,
  bool allowZero = false,

  /// Asks how the money is paid too.
  bool askMethod = false,

  /// Asks for a note, such as a reason, under this label.
  String? noteLabel,
  String? upiNote,
}) async {
  var amountText = initial?.toStringAsFixed(0) ?? '';
  var method = context.read<SettingsProvider>().defaultPaymentMethod;
  var note = '';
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
            Text(message, style: ctx.text.body),
            const SizedBox(height: 12),
            _PaymentFields(
              amount: amountText,
              method: askMethod ? method : null,
              min: min,
              max: max,
              allowZero: allowZero,
              onAmount: (v) => amountText = v,
              onMethod: (m) => method = m,
              upiNote: upiNote,
            ),
            if (noteLabel != null) ...[
              const SizedBox(height: 12),
              TextFormField(
                decoration: InputDecoration(labelText: noteLabel),
                maxLength: 200,
                validator: (v) => noteLabel.endsWith('*') && v!.trim().isEmpty
                    ? tr('Please enter a reason')
                    : null,
                onChanged: (v) => note = v,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Back'))),
        ElevatedButton(
          onPressed: () {
            if (formKey.currentState!.validate()) _confirm(ctx);
          },
          child: Text(confirm),
        ),
      ],
    ),
  );
  if (confirmed != true) return null;
  return (amount: double.parse(amountText), method: method, note: note.trim());
}

/// Asks for a reason and writes off the balance of [visit]. See
/// [showReceivePaymentDialog] for the return value.
Future<bool> showWriteOffDialog(BuildContext context, Visit visit) async {
  final provider = context.read<VisitProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final reason = await askReason(
    context,
    title: tr('Write Off'),
    message: tr('Write off {pendingAmount} '
        'still to be paid by {customer}?',
            {'pendingAmount': AppFormatters.formatCurrencyExact(visit.pendingAmount), 'customer': visit.customerName ?? tr('Unknown')}),
    confirm: tr('Write Off'),
  );
  if (reason == null) return false;

  await _save(messenger, tr('The write-off could not be saved. Please try again.'), () async {
    await provider.writeOffVisit(visit.id!, reason);
    return tr('{pendingAmount} written off',
        {'pendingAmount': AppFormatters.formatCurrencyExact(visit.pendingAmount)});
  });
  return true;
}

/// Asks for a reason and cancels [visit]. See [showReceivePaymentDialog] for
/// the return value.
Future<bool> showCancelVisitDialog(BuildContext context, Visit visit) async {
  final provider = context.read<VisitProvider>();
  final appointments = context.read<AppointmentProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final prepaid = visit.payments
      .where((p) => p.isPrepaid && !p.isCancelled)
      .fold(0.0, (sum, p) => sum + p.amount);
  final received = visit.totalPaid - prepaid;
  final reason = await askReason(
    context,
    title: tr('Cancel This Bill?'),
    message: [
      tr('The bill stays in the history but is left out of all totals. This cannot be undone.'),
      if (received > 0)
        tr(
            '{received} recorded as paid will no longer count as collected. Return it to the '
            'customer if you received it.',
            {'received': AppFormatters.formatCurrencyExact(received)}),
      if (prepaid > 0)
        tr('{prepaid} paid earlier can be used again.',
            {'prepaid': AppFormatters.formatCurrencyExact(prepaid)}),
    ].join('\n\n'),
    confirm: tr('Cancel Bill'),
  );
  if (reason == null) return false;

  await _save(messenger, tr('The bill could not be cancelled. Please try again.'), () async {
    final appointmentId = await provider.cancelVisit(visit.id!, reason);
    if (appointmentId == null) return tr('Bill cancelled');
    // The bill is already cancelled, so a failure here must not hide that.
    try {
      await appointments.onReopened(appointmentId);
    } catch (e) {
      debugPrint('Refreshing appointments failed: $e');
    }
    return tr('Bill cancelled. Its appointment is booked again.');
  });
  return true;
}

/// Asks for a reason and cancels [payment]. See [showReceivePaymentDialog] for
/// the return value.
Future<bool> showCancelPaymentDialog(BuildContext context, Payment payment) async {
  final provider = context.read<VisitProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final amount = AppFormatters.formatCurrencyExact(payment.amount);
  final reason = await askReason(
    context,
    title: tr('Cancel This Payment?'),
    message: [
      tr('This bill will have {amount} more to pay.', {'amount': amount}),
      if (payment.isPrepaid)
        tr('The {amount} paid earlier can be used again.', {'amount': amount}),
      tr('The cancelled payment stays in the history.'),
    ].join(' '),
    confirm: tr('Cancel Payment'),
  );
  if (reason == null) return false;

  await _save(messenger, tr('The payment could not be cancelled. Please try again.'), () async {
    await provider.cancelPayment(payment.id!, reason);
    return tr('Payment cancelled');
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
      title: Text(tr('Correct Payment')),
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
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Back'))),
        ElevatedButton(
          onPressed: () {
            if (formKey.currentState!.validate()) _confirm(ctx);
          },
          child: Text(tr('Save')),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;

  await _save(messenger, tr('The payment could not be corrected. Please try again.'), () async {
    await provider.correctPayment(
        payment.id!, reason.trim(), double.parse(amountText), method);
    return tr('Payment corrected');
  });
  return true;
}

/// Returns the reason entered, or null if the user went back.
Future<String?> askReason(BuildContext context,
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
            Text(message, style: ctx.text.body),
            const SizedBox(height: 12),
            _ReasonField(autofocus: true, onChanged: (v) => reason = v),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Back'))),
        ElevatedButton(
          onPressed: () {
            if (formKey.currentState!.validate()) _confirm(ctx);
          },
          style: ElevatedButton.styleFrom(backgroundColor: ctx.colors.textSecondary),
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
        decoration: InputDecoration(labelText: tr('Reason *')),
        maxLines: 2,
        autofocus: autofocus,
        validator: (v) =>
            v == null || v.trim().isEmpty ? tr('Please enter a reason') : null,
        onChanged: onChanged,
      );
}

class _PaymentFields extends StatefulWidget {
  final String amount;

  /// Null when only the amount is asked.
  final PaymentMethod? method;
  final double? min;
  final double? max;
  final bool allowZero;
  final ValueChanged<String> onAmount;
  final ValueChanged<PaymentMethod> onMethod;

  /// Set when the customer pays now, to show a UPI code with this note.
  final String? upiNote;
  const _PaymentFields({
    required this.amount,
    required this.method,
    required this.onAmount,
    required this.onMethod,
    this.min,
    this.max,
    this.allowZero = false,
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
            readOnly: widget.min != null && widget.min == widget.max,
            decoration: InputDecoration(labelText: tr('Amount *'), prefixText: '₹ '),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) => (widget.allowZero && double.tryParse(v!) == 0 ? null : validatePayment(v)) ??
                switch (widget.max) {
              final max? when double.parse(v!) > max =>
                tr('The most is {max}', {'max': AppFormatters.formatCurrency(max)}),
              _ => null,
            },
            onChanged: (v) {
              setState(() => _amount = v);
              widget.onAmount(v);
            },
          ),
          if (_method != null) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<PaymentMethod>(
            isExpanded: true,
            initialValue: _method,
            decoration: InputDecoration(labelText: tr('Payment Method')),
            items: PaymentMethodX.all
                .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                .toList(),
            onChanged: (m) {
              setState(() => _method = m!);
              widget.onMethod(m!);
            },
          ),
          ],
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
