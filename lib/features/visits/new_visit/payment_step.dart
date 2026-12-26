import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/models/customer_models.dart';
import '../../../core/models/visit_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/upi_payment_code.dart';
import '../bill_draft.dart';
import 'step_header.dart';

/// Step 3 of a new visit: the date, how it is paid, and saving.
class PaymentStep extends StatelessWidget {
  final BillDraft bill;
  final Customer customer;
  final DateTime visitDate;
  final bool isSaving;
  final bool isSaved;

  /// Called after [bill] was changed.
  final VoidCallback onChanged;
  final ValueChanged<DateTime> onDateChanged;
  final VoidCallback onSave;

  const PaymentStep({
    super.key,
    required this.bill,
    required this.customer,
    required this.visitDate,
    required this.isSaving,
    required this.isSaved,
    required this.onChanged,
    required this.onDateChanged,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StepHeader('Payment', Icons.payments_rounded, step: 2),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _VisitDate(
                  date: visitDate,
                  onChanged: isSaved ? null : onDateChanged,
                ),
                const SizedBox(height: 16),
                // Bill recap
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Customer',
                              style: AppText.body,
                            ),
                          ),
                          Text(
                            customer.name,
                            style: AppText.row,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Services',
                              style: AppText.body,
                            ),
                          ),
                          Text(
                            '${bill.lines.length} services',
                            style: AppText.row,
                          ),
                        ],
                      ),
                      if (bill.discountAmount > 0) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Discount',
                                style: AppText.body.copyWith(color: AppColors.success),
                              ),
                            ),
                            Text(
                              '- ${AppFormatters.formatCurrency(bill.discountAmount)}',
                              style: AppText.row.copyWith(color: AppColors.success),
                            ),
                          ],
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
                            style: AppText.title.copyWith(color: AppColors.primary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                if (bill.isEditing)
                  _PaidAlready(bill.paid)
                else ...[
                  for (final payment in bill.payments)
                    _PaymentEntry(
                      key: ObjectKey(payment),
                      bill: bill,
                      payment: payment,
                      visitDate: visitDate,
                      onChanged: onChanged,
                    ),
                  if (bill.canSplit)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () {
                          bill.split();
                          onChanged();
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add Another Payment Method'),
                      ),
                    ),
                ],
                const SizedBox(height: 24),

                // Pending info
                if (bill.total > 0)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: bill.pending > 0 ? AppColors.errorLight : AppColors.successLight,
                      borderRadius: BorderRadius.circular(AppRadius.medium),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          bill.pending > 0
                              ? Icons.pending_actions_rounded
                              : Icons.check_circle_rounded,
                          color: bill.pending > 0 ? AppColors.error : AppColors.success,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bill.status.label,
                                style: AppText.row.copyWith(color: bill.pending > 0 ? AppColors.error : AppColors.success),
                              ),
                              if (bill.pending > 0)
                                Text(
                                  'Pending: ${AppFormatters.formatCurrency(bill.pending)}',
                                  style: AppText.label.copyWith(color: AppColors.error),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 24),

                // Save button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: (isSaving || isSaved) ? null : onSave,
                    child: isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            isSaved
                                ? 'Bill Saved'
                                : (bill.isEditing ? 'Update Bill' : 'Save Bill'),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Shown while editing, when the payments can't be changed.
class _PaidAlready extends StatelessWidget {
  final double paid;
  const _PaidAlready(this.paid);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Amount paid (${AppFormatters.formatCurrency(paid)}) is unchanged here — use "Receive" on the bill to record new payments.',
              style: AppText.label,
            ),
          ),
        ],
      ),
    );
  }
}

/// The method and amount of one payment.
class _PaymentEntry extends StatefulWidget {
  final BillDraft bill;
  final BillPayment payment;
  final DateTime visitDate;
  final VoidCallback onChanged;
  const _PaymentEntry({
    super.key,
    required this.visitDate,
    required this.bill,
    required this.payment,
    required this.onChanged,
  });

  @override
  State<_PaymentEntry> createState() => _PaymentEntryState();
}

class _PaymentEntryState extends State<_PaymentEntry> {
  final _amountCtrl = TextEditingController();

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _setAmount(double amount) {
    widget.bill.setPaid(widget.payment, amount);
    widget.onChanged();
  }

  void _showAmount() {
    final text = widget.payment.amount.toStringAsFixed(0);
    _amountCtrl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bill = widget.bill;
    final payment = widget.payment;
    final isFirst = payment == bill.payments.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isFirst ? 'Payment Method' : 'Another Payment Method',
                style: AppText.row,
              ),
            ),
            if (!isFirst)
              IconButton(
                onPressed: () {
                  bill.payments.remove(payment);
                  widget.onChanged();
                },
                icon: const Icon(Icons.close_rounded, size: 20),
                tooltip: 'Remove This Payment',
              ),
          ],
        ),
        const SizedBox(height: 12),
        _PaymentMethodSelector(
          methods: bill.methodsFor(payment),
          selected: payment.method,
          onChanged: (method) {
            payment.method = method;
            widget.onChanged();
          },
        ),
        const SizedBox(height: 16),
        // The amount to pay is the rest of the bill until one is entered.
        if (payment.method == PaymentMethod.upi)
          UpiPaymentCode(
            amount: payment.amount > 0 ? payment.amount : bill.limitFor(payment),
            note: 'Bill of ${AppFormatters.formatDate(widget.visitDate)}',
          ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  hintText: '0',
                  labelText: bill.payments.length == 1
                      ? 'Amount Paid'
                      : '${payment.method.label} Amount',
                ),
                onChanged: (v) {
                  final value = double.tryParse(v) ?? 0;
                  _setAmount(value);
                  if (value > payment.amount) _showAmount();
                },
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton(
              onPressed: () {
                _setAmount(bill.limitFor(payment));
                _showAmount();
              },
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              ),
              child: Text(isFirst ? 'Full' : 'Rest'),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _VisitDate extends StatelessWidget {
  final DateTime date;

  /// Null once the bill is saved.
  final ValueChanged<DateTime>? onChanged;
  const _VisitDate({required this.date, required this.onChanged});

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: date.isAfter(today) ? today : date,
      firstDate: DateTime(now.year - 10),
      lastDate: today,
      helpText: 'Select Visit Date',
    );
    if (picked != null) onChanged!(picked);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onChanged == null ? null : () => _pick(context),
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.medium),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            const Icon(Icons.event_rounded, size: 20, color: AppColors.primary),
            const SizedBox(width: 12),
            const Text(
              'Visit Date',
              style: AppText.body,
            ),
            const Spacer(),
            Text(
              AppFormatters.formatDate(date),
              style: AppText.row,
            ),
            const SizedBox(width: 8),
            const Icon(Icons.edit_calendar_rounded, size: 18, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _PaymentMethodSelector extends StatelessWidget {
  final List<PaymentMethod> methods;
  final PaymentMethod selected;
  final ValueChanged<PaymentMethod> onChanged;

  const _PaymentMethodSelector({
    required this.methods,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: methods.map((m) {
        final isSelected = m == selected;
        return GestureDetector(
          onTap: () => onChanged(m),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primary : Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.medium),
              border: Border.all(color: isSelected ? AppColors.primary : AppColors.divider),
            ),
            child: Text(
              m.label,
              style: AppText.row.copyWith(color: isSelected ? Colors.white : AppColors.textSecondary),
            ),
          ),
        );
      }).toList(),
    );
  }
}
